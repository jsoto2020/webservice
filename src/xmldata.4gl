IMPORT com
IMPORT XML
IMPORT os
IMPORT util

FUNCTION xmldata(req,url)
  DEFINE req,req1 com.HttpServiceRequest,
         resp com.HttpResponse,
         url,mensaje,contenido,rnc_e,rnc_c,e_ncf,tipoecf,filexml,filefirmado,cmd,tmpfile,recibido,respuesta,codigo,original
        , ruta_originales,cmd1,codigo1,mensaje1,original1,data_rnc,ruta_tmp STRING,
         doc xml.DomDocument,phash,ohash VARCHAR(10),inser,selec CHAR(250),tipoRecepcion,tipooperacion CHAR(50),
           mensaje2 RECORD
             dgii,api string
            
           END RECORD,
             facturainterna,pfechafirmadigital CHAR(50),
           data1 STRING,
          #factura master
   xRNC_EMISOR VARCHAR(25),
xNOMBRE_EMISOR VARCHAR(100),
xRNC_COMPRADOR VARCHAR(25),
xNOMBRE_COMPRADOR VARCHAR(100),
xTIPOECF VARCHAR(2),
xENCF VARCHAR(13),
xMONTOGRABADOTOTAL DEC(16,2),
xMONTOGRABADOI1 DEC(16,2),
xMONTOGRABADOI3 DEC(16,2),
xITBIS1 DEC(16,2),
xTOTALITBIS DEC(16,2),
xTOTALITBIS1 DEC(16,2),
xMONTOTOTAL DEC(16,2),
#detalle factura
xINDICADORFACTURACION VARCHAR(1),
xNOMBREITEM VARCHAR(80),
xIndicadorBienoServicio VARCHAR(1),
xCantidadItem DEC(16,2),
xPrecioUnitarioItem DEC(16,2),
xMontoItem  DEC(16,2)
 DEFINE data RECORD
     usuario    VARCHAR(50),
     clave      VARCHAR(50),
     rnc        VARCHAR(11),
     tipo_documento SMALLINT
   END RECORD
   INITIALIZE mensaje2.* TO NULL
  LET ruta_originales = fgl_getenv("RUTA_XML_ORIGINALES")
    LET data_rnc = fgl_getenv("DATA_RNC")
    LET ruta_tmp=fgl_getenv("RUTA_XML_TMP")
 LET req1=req
 # CALL verificar_xml(req1) RETURNing codigo,respuesta
      TRY   
     
         LET doc = xml.DomDocument.Create()
         CALL doc.setFeature("whitespace-in-element-content",FALSE)
         LET cmd = req.readFileRequest()
DISPLAY "llego la data: ",cmd
         CALL doc.load(cmd)
       
     #   LET filexml = recibido

          
         LET tmpfile = ruta_tmp CLIPPED ,os.Path.baseName(cmd)#,".",os.Path.extension(cmd)
         LET original = ruta_originales CLIPPED,os.Path.baseName(cmd)
         CALL doc.save(original)
         CALL doc.save(tmpfile)
        
     #    CALL getxmldata(tmpfile) RETURNING rnc_e,rnc_c,e_ncf,tipoecf
     #    CALL doc.load(tmpfile)
         
     #    LET filexml = "./recibidos/recepcion/originales/",rnc_e CLIPPED,e_ncf CLIPPED,".",os.Path.extension(cmd)
         
      #   CALL doc.save(filexml)  
      #   CALL formaracuse(rnc_c,rnc_e,e_ncf) RETURNING filexml
       #  CALL firmadocumento(filexml) RETURNING filefirmado
      #   CALL doc.load(filefirmado)
      #   LET mensaje = doc.saveToString()
       LET data.usuario='lmsoto'
    LET data.clave='Lm5798379'
   
 CONNECT TO "sistemas" USER data.usuario USING data.clave
  CALL getdatos(original) RETURNING xRNC_EMISOR,xNOMBRE_EMISOR,xRNC_COMPRADOR,xNOMBRE_COMPRADOR,
xTIPOECF,xENCF,xMONTOGRABADOTOTAL,xMONTOGRABADOI1,xMONTOGRABADOI3,xITBIS1,xTOTALITBIS,xTOTALITBIS1,xMONTOTOTAL,
xINDICADORFACTURACION,xNOMBREITEM,xIndicadorBienoServicio,xCantidadItem,xPrecioUnitarioItem,xMontoItem,facturainterna
DISPLAY "xtiponcf: ",xtipoecf
{DISPLAY "datos recibido ",xRNC_EMISOR,xNOMBRE_EMISOR,xRNC_COMPRADOR,xNOMBRE_COMPRADOR,
xTIPOECF,xENCF,xMONTOGRABADOTOTAL,xMONTOGRABADOI1,xMONTOGRABADOI3,xITBIS1,xTOTALITBIS,xTOTALITBIS1,xMONTOTOTAL,
xINDICADORFACTURACION,xNOMBREITEM,xIndicadorBienoServicio,xCantidadItem,xPrecioUnitarioItem,xMontoItem,facturainterna,phash,pfechafirmadigital
LET inser="insert into api_log.dbo.facturas_master ",
       " ( numerofactura,RNC_EMISOR,NOMBRE_EMISOR,RNC_COMPRADOR,NOMBRE_COMPRADOR,",
        " TIPOECF,ENCF,MONTOGRABADOTOTAL,MONTOGRABADOI1,MONTOGRABADOI3,ITBIS1,TOTALITBIS,TOTALITBIS1,MONTOTOTAL) ",
        " values(?,?,?,?,?,?,?,?,?,?,?,?,?,?)"
        DISPLAY "inser3",inser
    PREPARE inscomando FROM inser
    EXECUTE inscomando USING facturainterna,xRNC_EMISOR,xNOMBRE_EMISOR,xRNC_COMPRADOR,xNOMBRE_COMPRADOR,
xTIPOECF,xENCF,xMONTOGRABADOTOTAL,xMONTOGRABADOI1,xMONTOGRABADOI3,xITBIS1,xTOTALITBIS,xTOTALITBIS1,xMONTOTOTAL
DISPLAY "inser1",inser
LET inser ="insert into api_log.dbo.facturas_detalle ",
"(numerofactura,INDICADORFACTURACION,NOMBREITEM,IndicadorBienoServicio,CantidadItem,PrecioUnitarioItem,MontoItem)",
" values(?,?,?,?,?,?,?)"

PREPARE inscomando1 FROM inser
EXECUTE inscomando1 USING facturainterna,xINDICADORFACTURACION,xNOMBREITEM,xIndicadorBienoServicio,xCantidadItem,xPrecioUnitarioItem,xMontoItem
      }
      DISPLAY "llego la data2: ",cmd
  IF xtipoEcf <> '32' THEN
     LET tipoRecepcion = "normal"
    
    END IF 
  
  IF xtipoEcf = '32' AND xMONTOTOTAL > 250000 THEN
     LET tipoRecepcion = "normal"
    
    
  END IF

  IF xtipoEcf = '32' AND xMONTOTOTAL < 250000 THEN

     LET tipoRecepcion = "consumo"

    
     
  END IF
        
      CALL verificar_xml(cmd) RETURNing codigo,respuesta
        DISPLAY "llego la data1: ",cmd
         DISPLAY "operacion",codigo,respuesta,cmd 
       IF codigo=200 THEN 

            LET selec="select tipo_operacion from api_log.dbo.companias a ",
                    " where a.rnc=?"

                PREPARE scomando FROM selec
                EXECUTE scomando INTO tipooperacion USING data_rnc
             DISPLAY "proceso",original,"operacion",tipooperacion,"rrcep",tipoRecepcion
   #        CALL procesoEncf(original,tipooperacion,tipoRecepcion,"","","nuevo",' ')
   #                                RETURNING phash,respuesta,codigo
   #                 LET ohash=phash
         

         LET mensaje2.dgii=respuesta
        # LET mensaje2.api=codigo
       LET data1 = util.JSON.stringify(mensaje2)
       DISPLAY "parse",data1,"hash ",ohash
          RETURN codigo,data1,ohash
         ELSE 
          LET mensaje2.dgii=respuesta
        # LET mensaje2.api=codigo
       LET data1 = util.JSON.stringify(mensaje2)
       DISPLAY "parse",data1
          RETURN codigo,data1,ohash
         END IF       
       CATCH
        LET mensaje2.dgii=respuesta
        # LET mensaje2.api=codigo
       LET data1 = util.JSON.stringify(mensaje2)
       DISPLAY "parse",data1
          RETURN codigo,data1,ohash
       END TRY
   
    
END FUNCTION

