IMPORT com
IMPORT XML
IMPORT os
IMPORT util
IMPORT security

DEFINE ambiente STRING
FUNCTION recepcion(req,url)
  DEFINE req com.HttpServiceRequest,
         resp com.HttpResponse,
         url,mensaje,rnc_comp,rnc_e,rnc_c,e_ncf,tipoecf,filexml,filefirmado,cmd,tmpfile,
         ruta_tmp,ruta_original,mensaje4,xml_contenido,tiporecepcion,xoperacion,krespuesta,formaPago,
         ruta_fileFirmados_FC,nombreFile STRING,
         doc om.DomDocument, 
         docu xml.DomDocument,
         out om.XmlReader,
         r om.XmlReader ,
         a om.SaxAttributes,
         rcode,xsucid,xbodega INT,kok BOOLEAN,
         xhash VARCHAR(6)
 DEFINE jrespuesta RECORD
    trackid,codigo,estado,rnc,encf,secuenciaUtilizada,fechaRecepcion,mensaje STRING,
    detalles DYNAMIC ARRAY OF RECORD valor,mensajes STRING END RECORD
 END RECORD 
 DEFINE mensaje2 RECORD
             dgii,api,url,fileFirmdo string
            
           END RECORD,
           data1,s,rs,chFechaFirma,xfechaEmision,qrurl,rutaFC STRING,
           montoTotal,montoPago DEC(16,2),
           fechaFirma DATETIME YEAR TO MINUTE

  DEFINE razonComprador,razonEmisor STRING,montoGravadoTotal,montoGravadoI1,
         montoGravadoI3,totalITBIS,totalITBIS1,totalITBIS3,
         montoExento DEC(16,2),
         codigoSeguridad VARCHAR(6),
         tipoIngresos,tipoPago SMALLINT
         
      LET ruta_tmp = FGL_GETENV("RUTA_XML_TMP")
      LET ruta_original = FGL_GETENV("RUTA_XML_ORIGINALES")
      LET rnc_comp = FGL_GETENV("DATA_RNC")
      LET rutaFc = FGL_GETENV("RUTA_XML_ORIGINALES_FC")
      LET ruta_fileFirmados_FC = FGL_GETENV("RUTA_XML_FIRMADOS_FC")
      
         LET docu = xml.DomDocument.Create()
         CALL docu.setFeature("whitespace-in-element-content",FALSE)
         LET cmd = req.readFileRequest()

         CALL docu.load(cmd)
        
        
         LET tmpfile =ruta_tmp CLIPPED,"/",os.Path.baseName(cmd),".xml"#,os.Path.extension(cmd)
         
         CALL docu.save(tmpfile)
         CALL getxmldata(tmpfile) RETURNING rnc_e, rnc_c, e_ncf, tipoecf, xfechaEmision, montoTotal,
                                                  razonEmisor,TipoIngresos,TipoPago,montoGravadoTotal,
                                                  montoGravadoI1,montoGravadoI3,totalITBIS,totalITBIS1,
                                                  totalITBIS3,
                                                  razonComprador,codigoSeguridad,
                                                          formaPago,montoPago  

                                                          
         
         IF rnc_e <> rnc_comp THEN
            LET mensaje4 = '{ "error": { "code":"invalid_client", "message":"Cliente inválido, no se puede firmar xml" } }'
            LET data1 = util.JSON.stringify(mensaje4)
            RETURN 401,data1
         END IF
         CALL docu.load(tmpfile)
         LET xml_contenido = docu.saveToString()

     #    CALL valida(rnc_e,xml_contenido) RETURNING rcode,mensaje4
     #    IF rcode <> 200 THEN
     #       LET mensaje4 = '{ "error": { "code":"validation_failed", "message":',mensaje4 CLIPPED,' } }'
     #       RETURN rcode,mensaje4    
     #    END IF
     
         LET xoperacion = 'adicionar'
         IF tipoecf <> "32" THEN
            LET filexml = ruta_original CLIPPED,"/",rnc_e CLIPPED,e_ncf CLIPPED,".xml"#,os.Path.extension(cmd)
            LET tiporecepcion = 'normal'
         END IF
         IF tipoecf = "32" THEN
            LET filexml = rutafc CLIPPED,rnc_e CLIPPED,e_ncf CLIPPED,".xml"#,os.Path.extension(cmd)
            DISPLAY "EN FC:",filexml
            LET tiporecepcion = 'normal32'
         END IF
         # ADICIONAR LA FECHA Y LA HORA A FIRMAR
  
         CALL add_fecha_hora_firma_str(xml_contenido,filexml) RETURNING rs,chFechaFirma

         CALL docu.loadFromString(rs) 
         
         CALL docu.save(filexml) 
         
      #   CALL formaracuse(rnc_c,rnc_e,e_ncf) RETURNING filexml
      #   CALL firmadocumento(filexml) RETURNING filefirmado
          LET ambiente = NULL
          CALL buscaAmbiente(rnc_e) 
          
          IF ambiente IS NULL THEN
            LET mensaje4 = '{ "error": { "code":"invalid_ambiente", "message":"Los ambientes de la DGII, TEST, PRODUCCION,CERTIFICACION" } }'
            RETURN 423, mensaje4   
          END IF
         --- Desde aqui cuando el eNCF no es 32
          IF  tipoecf <> "32" THEN
           
                   TRY
                  
                  
                  
                  LET krespuesta = 'NO TIENE RESPUESTA'
                      
                  CALL procesoEncf(filexml,ambiente,tiporecepcion,xsucid,xbodega,xoperacion,krespuesta,tipoecf)
                  RETURNING xhash,krespuesta,rcode,fileFirmado

               
         -- 1) No doble-codifiques: usa el JSON nativo que devuelve DGII
                  LET data1 = krespuesta

        -- 2) Persiste para auditoría con ese mismo JSON
                    CALL util.JSON.parse(krespuesta, jrespuesta)
                    CALL persist_xml_from_file(xml_contenido, jrespuesta.trackid, xhash, data1, jrespuesta.estado)

                    -- 3) Relee datos y arma el QR
                    CALL getxmldata(fileFirmado) RETURNING rnc_e, rnc_c, e_ncf, tipoecf, xfechaEmision, montoTotal,
                                                          razonEmisor,TipoIngresos,TipoPago,montoGravadoTotal,
                                                          montoGravadoI1,montoGravadoI3,totalITBIS,totalITBIS1,
                                                          totalITBIS3,
                                                          razonComprador,codigoSeguridad,
                                                          formaPago,montoPago  
                    LET rnc_comp = rnc_c
                    CALL qrcode(rnc_comp, rnc_e, e_ncf, xfechaEmision, montoTotal, chFechaFirma, xhash,tipoecf)
                    RETURNING qrurl

                    -- 4) Anexa hash, fechaFirmaDigital y qrcodeurl al JSON (sin romperlo)
                    IF data1 IS NULL OR LENGTH(data1) = 0 THEN
                       LET data1 = "{}"
                    END IF
                    DISPLAY "QRCOD: ",qrurl
                    IF jrespuesta.estado = "Aceptado" OR jrespuesta.estado = 'Aceptado Condicional' OR 
                       jrespuesta.estado = 'En Proceso'  THEN
                       
                    -- data1 es un objeto JSON que termina en '}' ? lo recorto 1 char y agrego nuevos pares
                        LET data1 = data1.subString(1, LENGTH(data1)-1),
                                  ',"hash":',               util.JSON.stringify(xhash),
                                  ',"fechaFirmaDigital":',  util.JSON.stringify(chFechaFirma),
                                  ',"qrcodeurl":',          util.JSON.stringify(qrurl),
                                  '}'
                    ELSE
                         LET data1 = data1.subString(1, LENGTH(data1)-1),
                                  ',"hash":',               NULL,
                                  ',"fechaFirmaDigital":',  NULL,
                                  ',"qrcodeurl":',          NULL,
                                  '}'
                    END IF
                     
                    
            
               CATCH
                 LET mensaje2.dgii="Falla en el proceso del envia file"
                 LET data1 = util.JSON.stringify(mensaje2)
                 LET rcode = 401 
                  
               END TRY
           ELSE
              IF   tipoecf = "32" THEN
                   LET nombreFile = os.Path.baseName(filexml)
               -- TEngo que firmar el file original, esto se va a guardar en la ruta de files firmados
                  CALL firmadocumento(filexml,tipoecf) RETURNING filefirmado
                  -- Buscar el hash en ese file firmado
                  CALL getxmldata(filefirmado) RETURNING rnc_e, rnc_c, e_ncf, tipoecf, xfechaEmision, montoTotal,
                                                          razonEmisor,TipoIngresos,TipoPago,montoGravadoTotal,
                                                          montoGravadoI1,montoGravadoI3,totalITBIS,totalITBIS1,
                                                          totalITBIS3,razonComprador,codigoSeguridad,
                                                          formaPago,montoPago 
           {       DISPLAY "DATOS GETDATA: ",rnc_e,"-", rnc_c,"-", e_ncf, "-",tipoecf, "-",xfechaEmision,"-", montoTotal,
                                                         "-", razonEmisor,"-",TipoIngresos,"-",TipoPago,"-",montoGravadoTotal,
                                                          "-",montoGravadoI1,"-",montoGravadoI3,"-",totalITBIS,"-",totalITBIS1,
                                                          "-",totalITBIS3,
                                                          "-",razonComprador,"-",codigoSeguridad }
                  -- Luego debo mover ese file firmado a firmados/FC
                  
                  --- Adicionar el hash en el codigo de seguridad en rfce_build_xml
                  -- Anexa hash, fechaFirmaDigital y qrcodeurl al JSON (sin romperlo)
                  IF montoGravadoI1 IS NULL THEN
                     LET montoGravadoI1 =0
                  END IF
                  IF totalITBIS3 IS NULL THEN
                     LET totalITBIS3 =0
                  END IF
                  IF montoExento IS NULL THEN
                     LET montoExento =0
                  END IF
                  IF montoGravadoI3 IS NULL THEN
                     LET montoGravadoI3 =0
                  END IF
                  LET rnc_comp = rnc_c
                   CALL rfce_build_xml(tipoecf,e_ncf,tipoIngresos,tipoPago,rnc_e,razonEmisor,
                                   xfechaEmision,rnc_comp,razonComprador,montoGravadoTotal,montoGravadoI1,
                                   montoGravadoI3,montoExento,totalITBIS,totalITBIS1,totalITBIS3,
                                   montoTotal,codigoSeguridad,formaPago,montoPago)
                    RETURNING xml_contenido
                    
         
                  --- guardar el XML en el originales, no en el FC
                 CALL docu.loadFromString(xml_contenido)
                  CALL docu.save(filexml)
                  --- ejecutar el procesoEncf para firme y envie el resumen

                  CALL procesoEncf(filexml,ambiente,tiporecepcion,xsucid,xbodega,xoperacion,krespuesta,"02")
                  RETURNING xhash,krespuesta,rcode,fileFirmado

                  IF rcode <> 200 THEN
                     RETURN rcode,krespuesta
                  END IF
         -- 1) No doble-codifiques: usa el JSON nativo que devuelve DGII
                  LET data1 = krespuesta

        -- 2) Persiste para auditoría con ese mismo JSON
        
                    CALL util.JSON.parse(krespuesta, jrespuesta)
                    CALL persist_xml_from_file(xml_contenido, jrespuesta.trackid, xhash, data1, jrespuesta.estado)

                    CALL qrcode(rnc_comp, rnc_e, e_ncf, xfechaEmision, montoTotal, chFechaFirma, codigoseguridad,tipoecf)
                    RETURNING qrurl

       DISPLAY "retorne: ",qrurl," estado: ",jrespuesta.estado
                         
                    IF data1 IS NULL OR LENGTH(data1) = 0 THEN
                       LET data1 = "{}"
                    END IF

                    IF jrespuesta.estado = "Aceptado" OR jrespuesta.estado = 'Aceptado Condicional' OR  
                       jrespuesta.estado = 'En Proceso' THEN
                    -- data1 es un objeto JSON que termina en '}' ? lo recorto 1 char y agrego nuevos pares
                        LET data1 = data1.subString(1, LENGTH(data1)-1),
                                  ',"hash":',               util.JSON.stringify(xhash),
                                  ',"fechaFirmaDigital":',  util.JSON.stringify(chFechaFirma),
                                  ',"qrcodeurl":',          util.JSON.stringify(qrurl),
                                  '}'
                    ELSE
                         LET data1 = data1.subString(1, LENGTH(data1)-1),
                                  ',"hash":',               NULL,
                                  ',"fechaFirmaDigital":',  NULL,
                                  ',"qrcodeurl":',          NULL,
                                  '}'
                    END IF

          END IF 
        END IF  
    RETURN rcode,data1
END FUNCTION
PUBLIC FUNCTION add_fecha_hora_firma_str(p_xml , p_filexml )
  DEFINE doc   xml.DomDocument
  DEFINE root  xml.DomNode
  DEFINE elem  xml.DomNode
  DEFINE text  xml.DomNode
  DEFINE fecha DATETIME YEAR TO SECOND
  DEFINE chFecha STRING
  DEFINE outXml, p_xml, p_filexml STRING 

  -- 1) Cargar el XML desde STRING
  
  TRY
    LET doc = xml.DomDocument.CreateDocument("tmpfile") 
    CALL doc.loadFromString(p_xml)
  CATCH
    DISPLAY SFMT("No se pudo cargar el XML desde STRING. STATUS=%1  ERR=%2",
               STATUS, sqlca.sqlerrm)
    RETURN NULL
  END TRY

  -- 2) Construir valor de FechaHoraFirma
  LET fecha    = CURRENT
  LET chFecha  = util.Datetime.format(fecha, "%d-%m-%Y %H:%M:%S")

  -- 3) Ubicar raíz y anexar el nuevo elemento al final
  LET root = doc.getDocumentElement()
  IF root IS NULL THEN
    DISPLAY "XML inválido: no se encontró el elemento raíz."
    RETURN NULL
  END IF

  LET elem = doc.createElement("FechaHoraFirma")
  LET text = doc.createTextNode(chFecha)
  CALL elem.appendChild(text)
  CALL root.appendChild(elem)   -- lo coloca como último hijo del root

  -- (Opcional) si deseas forzar indentación/encoding, ajusta features aquí:
  -- CALL doc.setFeature("indent", TRUE)
  -- CALL doc.setXmlEncoding("UTF-8")

  -- 4) Guardar en disco y devolver el XML actualizado como STRING
  TRY
    CALL doc.save(p_filexml)
  CATCH
    DISPLAY SFMT("No se pudo guardar el XML en '%1'. STATUS=%2  ERR=%3",
               p_filexml, STATUS, sqlca.sqlerrm)
    -- seguimos y devolvemos el STRING para no perder el resultado
  END TRY

  LET outXml = doc.saveToString()  -- devuelve el XML como STRING
  RETURN outXml,chfecha
END FUNCTION
-- Lee el archivo en STRING y lo guarda con el SP
FUNCTION persist_xml_from_file(xml_path STRING, trackid STRING, hash_orig STRING,rdgii STRING,restado STRING)
  DEFINE f,j STRING
  DEFINE ok SMALLINT,
         todobien BOOLEAN,
         usuario,clave VARCHAR(50)
  DEFINE doc   xml.DomDocument

    LET doc = xml.DomDocument.CreateDocument("tmpfile") 
  -- Carga el archivo completo (ajusta a tu utilidad de I/O si tienes wrapper propio)
 # CALL doc.load(xml_path)  -- Usa tu helper; si no tienes, lee por canal y acumula en TEXT
 # LET f = doc.saveToString()

  LET usuario = 'conectarse'
  LET clave = 'XLmmjvsd2020'
  
  CONNECT TO "api" USER usuario USING clave

  PREPARE st FROM "{ call dbo.usp_SaveECF_debug(?, ?, ?, ?, ?, ?, ?) }";
  LET ok = 0
  LET j = NULL
  DISPLAY "len(xml_enviado)=", LENGTH(f)

  EXECUTE st USING xml_path IN, trackid IN, hash_orig IN, rdgii IN, restado IN, ok OUT, j OUT

  DISPLAY "sqlcode=", sqlca.sqlcode, " sqlstate=", sqlca.sqlcode, " errtext=", sqlca.sqlawarn
  DISPLAY "SP OUT ok=", ok, " len(err_json)=", LENGTH(j), " err_json=", j CLIPPED

  IF ok = 0 THEN
     LET todobien = FALSE
  ELSE
     LET todobien = TRUE  
  END IF
  DISCONNECT CURRENT
#  RETURN todobien
END FUNCTION
FUNCTION persist_dgii_response(trackid STRING, http_status INTEGER, dgii_json STRING) 
  DEFINE ok SMALLINT, err_json STRING,
         usuario,clave VARCHAR(50)

  LET usuario = 'conectarse'
  LET clave = 'XLmmjvsd2020'
  
  CONNECT TO "api" USER usuario USING clave

  PREPARE st FROM "{ call dbo.usp_SaveECF_Receipt(?, ?, ?, ?, ?) }"
  EXECUTE st USING trackid IN, http_status IN, dgii_json IN, ok OUT, err_json OUT
  #DISPLAY "SaveReceipt ok=", ok, " err=", err_json CLIPPED

  DISCONNECT CURRENT
END FUNCTION
FUNCTION qrcode(rncComprador,rncEmisor,pcodigodgii,xfecha,montoTotal,chfechafirmadigital,rhash,tipoencf)
   DEFINE pcodigodgii CHAR(13),
          dataqrcode,rncEmisor,rncComprador,rhash,chfechafirmadigital STRING,
          xfecha DATE,
          tipoencf VARCHAR(2),
          montoTotal DEC(16,2)
       DISPLAY "QUE LLEGA: ",ambiente,"-",'-',tipoencf,"-", montoTotal
     IF ambiente = 'produccion' THEN
        IF tipoencf <> '32' THEN
                LET dataqrcode ='https://ecf.dgii.gov.do/ecf/consultatimbre?rncemisor=',rncEmisor CLIPPED,
                           "&rnccomprador=",rncComprador CLIPPED,"&encf=",pcodigodgii CLIPPED,
                           "&fechaemision=",xfecha USING 'dd-mm-yyyy',
                           "&montototal=",montoTotal USING "<<<<<<<<#.##",
                           "&fechafirma=",chfechafirmadigital,
                           "&codigoseguridad=",rhash CLIPPED
            END IF
            IF tipoencf = '32' AND montoTotal > 250000 THEN
                LET dataqrcode ='https://ecf.dgii.gov.do/ecf/consultatimbre?rncemisor=',rncEmisor CLIPPED,
                           "&rnccomprador=",rncComprador CLIPPED,"&encf=",pcodigodgii,
                           "&fechaemision=",xfecha USING 'dd-mm-yyyy',
                           "&montototal=",montoTotal USING "<<<<<<<<#.##",
                           "&fechafirma=",chfechafirmadigital,
                           "&codigoseguridad=",rhash CLIPPED
            END IF
            IF tipoencf = '32' AND montoTotal < 250000 THEN
                  LET dataqrcode ='https://fc.dgii.gov.do/ecf/consultatimbrefc?rncemisor=',rncEmisor CLIPPED,
                           "&encf=",pcodigodgii CLIPPED,
                           "&montototal=",montoTotal USING "<<<<<<<<#.##",
                           "&codigoseguridad=",rhash CLIPPED
                           
            #('https://fc.dgii.gov.do/testecf/consultatimbrefc?rncemisor=' +infomyempresa.rnc+ '&encf='+ECF.eNCF+'&montototal='+CurrToStr(ecf.MontoTotal)+'&codigoseguridad='+ecf.CodigoSeguridadeCF
          END IF
        END IF
        IF ambiente = 'test' THEN
            IF tipoencf <> '32' THEN
                    LET dataqrcode ='https://ecf.dgii.gov.do/testecf/consultatimbre?rncemisor=',rncEmisor CLIPPED,
                               "&rnccomprador=",rncComprador CLIPPED,"&encf=",pcodigodgii CLIPPED,
                               "&fechaemision=",xfecha USING 'dd-mm-yyyy',
                               "&montototal=",montoTotal USING "<<<<<<<<#.##",
                               "&fechafirma=",chfechafirmadigital,
                               "&codigoseguridad=",rhash CLIPPED
                END IF
                IF tipoencf = '32' AND montoTotal > 250000 THEN
                    LET dataqrcode ='https://ecf.dgii.gov.do/testecf/consultatimbre?rncemisor=',rncEmisor CLIPPED,
                               "&rnccomprador=",rncComprador CLIPPED,"&encf=",pcodigodgii,
                               "&fechaemision=",xfecha USING 'dd-mm-yyyy',
                               "&montototal=",montoTotal USING "<<<<<<<<#.##",
                               "&fechafirma=",chfechafirmadigital,
                               "&codigoseguridad=",rhash CLIPPED
                END IF
                IF tipoencf = '32' AND montoTotal < 250000 THEN
                      LET dataqrcode ='https://fc.dgii.gov.do/testecf/consultatimbrefc?rncemisor=',rncEmisor CLIPPED,
                               "&encf=",pcodigodgii CLIPPED,
                               "&montototal=",montoTotal USING "<<<<<<<<#.##",
                               "&codigoseguridad=",rhash CLIPPED
                               
                #('https://fc.dgii.gov.do/testecf/consultatimbrefc?rncemisor=' +infomyempresa.rnc+ '&encf='+ECF.eNCF+'&montototal='+CurrToStr(ecf.MontoTotal)+'&codigoseguridad='+ecf.CodigoSeguridadeCF
              END IF
        END IF
        IF ambiente = 'certificacion' THEN
            IF tipoencf <> '32' THEN
                    LET dataqrcode ='https://ecf.dgii.gov.do/CerteCF/consultatimbre?rncemisor=',rncEmisor CLIPPED,
                               "&rnccomprador=",rncComprador CLIPPED,"&encf=",pcodigodgii CLIPPED,
                               "&fechaemision=",xfecha USING 'dd-mm-yyyy',
                               "&montototal=",montoTotal USING "<<<<<<<<#.##",
                               "&fechafirma=",chfechafirmadigital,
                               "&codigoseguridad=",rhash CLIPPED
                END IF
                IF tipoencf = '32' AND montoTotal > 250000 THEN
                    LET dataqrcode ='https://ecf.dgii.gov.do/CerteCF/consultatimbre?rncemisor=',rncEmisor CLIPPED,
                               "&rnccomprador=",rncComprador CLIPPED,"&encf=",pcodigodgii,
                               "&fechaemision=",xfecha USING 'dd-mm-yyyy',
                               "&montototal=",montoTotal USING "<<<<<<<<#.##",
                               "&fechafirma=",chfechafirmadigital,
                               "&codigoseguridad=",rhash CLIPPED
                END IF
                IF tipoencf = '32' AND montoTotal < 250000 THEN
                      LET dataqrcode ='https://fc.dgii.gov.do/CerteCF/consultatimbrefc?rncemisor=',rncEmisor CLIPPED,
                               "&encf=",pcodigodgii CLIPPED,
                               "&montototal=",montoTotal USING "<<<<<<<<#.##",
                               "&codigoseguridad=",rhash CLIPPED
                               
                #('https://fc.dgii.gov.do/testecf/consultatimbrefc?rncemisor=' +infomyempresa.rnc+ '&encf='+ECF.eNCF+'&montototal='+CurrToStr(ecf.MontoTotal)+'&codigoseguridad='+ecf.CodigoSeguridadeCF
              END IF
        END IF
    RETURN dataqrcode
END FUNCTION
FUNCTION buscaAmbiente(rncEmpresa)
  DEFINE rncEmpresa,usuario,clave VARCHAR(50)

  
  LET usuario = 'conectarse'
  LET clave = 'XLmmjvsd2020'
  
  CONNECT TO "api" USER usuario USING clave

  SELECT a.tipo_operacion INTO ambiente FROM companias a
  WHERE a.rnc = rncEmpresa
  
  DISCONNECT CURRENT
END FUNCTION
