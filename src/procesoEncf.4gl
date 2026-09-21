import os
import com
import xml
import util
IMPORT util

TYPE tMensaje RECORD
  codigo STRING,
  valor  STRING
END RECORD

TYPE tRespDGII RECORD
  codigo               INTEGER,      -- 1=OK, 2=Rechazado, etc. (cuando venga)
  estado               STRING,       -- "Aceptado" | "Rechazado" | etc.
  encf                 STRING,
  secuenciaUtilizada   BOOLEAN,
  hash                 STRING,
  fechaFirmaDigital    STRING,
  qrcodeurl            STRING,
  trackId              STRING,
  mensajes             DYNAMIC ARRAY OF tMensaje
END RECORD

TYPE consultaRespuesta RECORD
   trackid,
   codigo,
   estado,
   rnc,
   encf,
   secuenciaUtilizada,
   fechaRecepcion STRING,
   mensajes       DYNAMIC ARRAY OF tmensaje 
END RECORD
   DEFINE dgiimensaje RECORD
      codigo,estado,mensajes,encf,secuenciaUtilizada STRING
   END RECORD
   
    DEFINE mensaje RECORD
             dgii,api,url string
           END RECORD
    DEFINE url_semilla, url_validasemilla,url_anulacion,
           url_recepcion,url_consulta,url_consulta_timbre STRING
    DEFINE codigo,tokenxml,nombreFile,filexml,token,respuesta,ruta_firmados,rutaSemilla,rutaCert STRING
    DEFINE doc xml.DomDocument,
            xfacturainterna,gsucid,gbodega INT,
            goperacion VARCHAR(30)
            
     DEFINE mensaje2 RECORD
            dgii,api,url,direccion string
            
     END RECORD,
           data1,
         ruta_filesFirmado_FC STRING
    
    
FUNCTION procesoEncf(fileporfirmar,ambiente,tiporecepcion,xsucid,xbodega,xoperacion,krespuesta,tipoEncf)
     DEFINE fileporfirmar,rtoken,ambiente,tiporecepcion,krespuesta,fileporfirmar1 STRING,
            xhash VARCHAR(6),xfechafirmadigital VARCHAR(50),
            xsucid,xbodega INT,
            xoperacion CHAR(30)
   
  DEFINE tipoEncf STRING

  
   CALL STARTLOG("procesoencf.txt")

 #    LET ptipoRecepcion = tiporecepcion

     LET ruta_firmados = fgl_getenv("RUTA_XML_FIRMADOS")
     LET rutaSemilla = fgl_getenv("RUTA_SEMILLA")
     LET rutaCert = fgl_getenv("RUTA_CERT")
     LET ruta_filesFirmado_FC =fgl_getenv("RUTA_XML_FIRMADOS_FC")
     
     IF ambiente <> "produccion" THEN
        IF ambiente <> "test" THEN
        LET respuesta = "no llego bien ",ambiente
        LET mensaje.api=respuesta
        RETURN ' ',util.JSON.stringify(mensaje),'400','no tiene'
        END IF
     END IF
     
   #   LET xambiente = ambiente
      CALL urls(ambiente,tiporecepcion)
    {
      SELECT a.valor,a.fecha INTO rtoken,xfecha
      FROM token a
 DISPLAY "tiempos: ",xfecha," ",CURRENT  HOUR TO MINUTE}
  #    IF CURRENT  HOUR TO MINUTE- xfecha > "0:44" THEN
  
         CALL buscatoken() RETURNING codigo, tokenxml
          
         IF codigo <> "200" THEN
            LET respuesta = "respuesta buscatoken: ",tokenxml," ",codigo
             LET mensaje2.dgii=respuesta
       LET data1 = util.JSON.stringify(mensaje2)
       DISPLAY "parse",data1
          RETURN '',data1,400
         END IF

      
          LET gsucid = xsucid
          LET gbodega = xbodega
          LET goperacion = xoperacion
      
      # Create DomDocument object
      LET doc = xml.DomDocument.Create()
      # Notice that whitespaces are significant in cryptography, 
      # therefore it is recommended to remove unnecessary ones 
      CALL doc.setFeature("whitespace-in-element-content",FALSE)

      CALL doc.loadFromString(tokenxml)
  
       CALL doc.save(rutaSemilla||"/TokenString.xml")
      
     #FIRMA SEMILLA
        
        IF os.Path.exists(rutaSemilla||"/TokenString.xml") THEN
            CALL firmasemilla()
        ELSE
           LET respuesta = "NO PUDE CREAR SEMILLA"
            LET mensaje2.dgii=respuesta
            LET data1 = util.JSON.stringify(mensaje2)
  
          RETURN '',data1,400,respuesta
        END IF
        
        IF os.Path.exists(rutaSemilla||"/Signature.xml") THEN
           CALL validasemilla() RETURNING codigo,respuesta
           
           IF codigo = 400 THEN
           
               LET mensaje2.dgii=respuesta
       LET data1 = util.JSON.stringify(mensaje2)
  
          RETURN '',data1,400,mensaje2.dgii
           END IF
          
        ELSE
           LET respuesta =  "NO ENCONTRE LA SEMILLA FIRMADA"
           
            LET mensaje2.dgii=respuesta
       LET data1 = util.JSON.stringify(mensaje2)
          RETURN '',data1,400,respuesta   
        END IF
        
        IF respuesta IS NOT NULL THEN 
            LET doc = xml.DomDocument.Create()
            
            CALL doc.loadFromString(respuesta)
            CALL doc.save(rutaSemilla||"/RespuestaValida.xml")
            
            CALL gettoken() RETURNING rtoken
            LET token = rtoken
        #    UPDATE token SET valor = rtoken,fecha=getdate()
            
        ELSE
            LET respuesta =  "NO TENEMOS RESPUESTA DE VALIDA SEMILLA"
            LET mensaje2.dgii=respuesta
            LET data1 = util.JSON.stringify(mensaje2)
            RETURN '',data1,400,respuesta 
        END IF
   #   ELSE
   #   DISPLAY "en validar semilla"
   #        CALL validasemilla() RETURNING codigo,respuesta
   #        IF codigo = 400 THEN
   #           RETURN ' ',respuesta,'400'   
   #        END IF  
   #   END IF
      IF xoperacion = 'anular' THEN
   CALL firmadocumento(fileporfirmar, 'AN') RETURNING fileporfirmar1
   LET filexml = ruta_firmados CLIPPED, os.Path.baseName(fileporfirmar)
   CALL enviaAnulacion(token, filexml) RETURNING codigo, respuesta
   RETURN '', respuesta, codigo, filexml
END IF
# CUANDO EL PROCESO NO ES FIRMAR EL DOCUMENTO
DISPLAY "xoperacion: ",xoperacion
 IF xoperacion <> 'consultatrackid' AND xoperacion <> 'consultastatus'  THEN 
  LET filexml = fileporfirmar
  CALL firmadocumento(fileporfirmar,tipoEncf) RETURNING fileporfirmar1
  LET filexml = ruta_firmados CLIPPED,os.Path.baseName(fileporfirmar)
  #DISPLAY "file a enviar :",filexml
   LET nombreFile = os.Path.baseName(filexml)
   IF tipoEncf = "32" THEN
      LET ruta_filesFirmado_FC = ruta_filesFirmado_FC CLIPPED
      LET filexml = ruta_filesFirmado_FC CLIPPED
    
   END IF   
 
 
   CALL enviafiles(token,filexml) RETURNING codigo,respuesta
    CALL gethash(filexml) RETURNING xhash,xfechafirmadigital,xfacturainterna

#   UPDATE vetb00002 SET hash = xhash WHERE factura = xfacturainterna AND sucid = xsucid
  ELSE
     IF xoperacion = 'consultatrackid' THEN
        LET token = " Bearer ",token
        CALL consultaResultado(token,krespuesta) RETURNING codigo, respuesta
     END IF
     IF xoperacion = 'consultastatus' THEN
        LET token = " ApiKey ",token
        CALL obtenerStatus(token) 
     END IF
  END IF

  RETURN xhash,respuesta,codigo,filexml
END FUNCTION
FUNCTION firmadocumento(fileafirmar,tipoEcf)
 DEFINE doc xml.DomDocument
  DEFINE doc2 xml.DomDocument
  DEFINE root xml.DomNode
  DEFINE node xml.DomNode
  DEFINE signNode xml.DomNode,
         tipoEcf VARCHAR(2)
  
  DEFINE sig xml.Signature
  DEFINE key xml.CryptoKey
  DEFINE cert xml.CryptoX509
  DEFINE index INTEGER,
         fileafirmar STRING
    LET rutaCert = fgl_getenv("RUTA_CERT")
    LET ruta_firmados = fgl_getenv("RUTA_XML_FIRMADOS")
    LET ruta_filesFirmado_FC =fgl_getenv("RUTA_XML_FIRMADOS_FC")

  # Create DomDocument object
  LET doc = xml.DomDocument.Create()
  # Notice that whitespaces are significant in cryptography, 
  # therefore it is recommended to remove unnecessary ones 
  CALL doc.setFeature("whitespace-in-element-content",FALSE)

  LET nombreFile = os.Path.baseName(fileafirmar)
  LET ruta_filesFirmado_FC = ruta_filesFirmado_FC CLIPPED,nombreFile CLIPPED
  LET filexml = fileafirmar
    
    CALL doc.load(fileafirmar)
    
 TRY
  
    
    # Create rsa key
    
    LET key = xml.CryptoKey.Create("http://www.w3.org/2001/04/xmldsig-more#rsa-sha256")
    #CALL key.loadPEM(".\\cert\\marmotech\\onlyRSA.pem")
    CALL key.loadPEM(rutaCert clipped||"/onlyRSA.pem")
    
   
    # Create an X509 certificate with the constructor of the CryptoX509 class.
    LET cert = xml.CryptoX509.Create()
    CALL cert.setFeature("X509Certificate",TRUE)
    
    # Load the X509 certificate associated to the RSA or DSA private key into the CryptoKey object.
  #  CALL cert.loadPEM("cert509.crt")
    CALL cert.loadPEM(rutaCert clipped||"/onlyCert.pem")
    
    # Create signature object with the key to use
    LET sig = xml.Signature.Create()
    # Assign the CryptoKey object to the Signature object.
    CALL sig.setKey(KEY)
    
    # Assign the CryptoX509 object to the Signature object.
    CALL sig.setCertificate(cert)
    
    # Set XML node to be signed. In our case, the entire document
 #   LET index = sig.createReference("",
 #     "http://www.w3.org/2001/04/xmlenc#sha256")
           LET index = sig.createReference('""',
            "http://www.w3.org/2001/04/xmlenc#sha256")

    # Add enveloped method to not take the XML signature node into account 
    # when computing the entire document.
    CALL sig.appendReferenceTransformation(index,
            "http://www.w3.org/2000/09/xmldsig#enveloped-signature",doc.getDocumentElement())
    # Set canonicalization method on the XML fragment to be signed.
    
    # Compute enveloped signature
    CALL sig.compute(doc)
    # Retrieve signature document
    LET doc2=sig.getDocument()
    # Append the signature node to the original document to get 
    # a valid enveloped signature
    # Notice that the enveloped signature can be added anywhere in the 
    # original document
    LET signNode = doc2.getDocumentElement() # Get Signature node
    # Import it into the original document
    LET node = doc.importNode(signNode,true) 
    # Retrieve the original document root node
    LET root = doc.getDocumentElement() 
    
    # Append the signature node as last child of the original document
    CALL root.appendChild(node) 
    # Save document with enveloped signature back to disk
    CALL doc.setFeature("format-pretty-print",TRUE)
    LET fileafirmar = ruta_firmados CLIPPED,os.Path.baseName(fileafirmar)

    IF tipoEcf <> "32" THEN    
       CALL doc.save(fileafirmar)
    END IF
    IF tipoEcf = "32" THEN
       CALL doc.save(ruta_filesFirmado_FC)
       LET fileafirmar = ruta_filesFirmado_FC
    END IF
   #   DISPLAY "file firmado", fileafirmar
RETURN fileafirmar
  CATCH
    DISPLAY "Unable to create an enveloped signature :",status," ",sqlca.sqlerrm
    DISPLAY "aqui"
  END TRY

END FUNCTION
FUNCTION firmasemilla()
 DEFINE doc xml.DomDocument
  DEFINE doc2 xml.DomDocument
  DEFINE root xml.DomNode
  DEFINE node xml.DomNode
  DEFINE signNode xml.DomNode
  
  DEFINE sig xml.Signature
  DEFINE key xml.CryptoKey
  DEFINE cert xml.CryptoX509
  DEFINE index INTEGER
  LET rutaCert = fgl_getenv("RUTA_CERT")
   # Create DomDocument object
  LET doc = xml.DomDocument.Create()
  # Notice that whitespaces are significant in cryptography, 
  # therefore it is recommended to remove unnecessary ones 
  CALL doc.setFeature("whitespace-in-element-content",FALSE)

  LET filexml = rutaSemilla||"/TokenString.xml"

  IF os.Path.exists(filexml) THEN
     CALL doc.load(filexml)
  ELSE
    DISPLAY "NO LO ENCONTRE"
    RETURN
  END IF  
 TRY
    
    # Create rsa key
    LET key = xml.CryptoKey.Create("http://www.w3.org/2001/04/xmldsig-more#rsa-sha256")
    CALL key.loadPEM(rutaCert||"/onlyRSA.pem")

    # Create an X509 certificate with the constructor of the CryptoX509 class.
    LET cert = xml.CryptoX509.Create()
    CALL cert.setFeature("X509Certificate",TRUE)
    
    # Load the X509 certificate associated to the RSA or DSA private key into the CryptoKey object.
  #  CALL cert.loadPEM("cert509.crt")
    CALL cert.loadPEM(rutaCert||"/onlyCert.pem")
    
    # Create signature object with the key to use
    LET sig = xml.Signature.Create()
    # Assign the CryptoKey object to the Signature object.
    CALL sig.setKey(KEY)
    
    # Assign the CryptoX509 object to the Signature object.
    CALL sig.setCertificate(cert)
    
    # Set XML node to be signed. In our case, the entire document
 #   LET index = sig.createReference("",
 #     "http://www.w3.org/2001/04/xmlenc#sha256")
           LET index = sig.createReference('""',
            "http://www.w3.org/2001/04/xmlenc#sha256")

    # Add enveloped method to not take the XML signature node into account 
    # when computing the entire document.
    CALL sig.appendReferenceTransformation(index,
            "http://www.w3.org/2000/09/xmldsig#enveloped-signature",doc.getDocumentElement())
    # Set canonicalization method on the XML fragment to be signed.
 #   CALL sig.appendReferenceTransformation(index,
 #           "http://www.w3.org/2001/10/xml-exc-c14n#")
    # Compute enveloped signature
    CALL sig.compute(doc)
    # Retrieve signature document
    LET doc2=sig.getDocument()
    # Append the signature node to the original document to get 
    # a valid enveloped signature
    # Notice that the enveloped signature can be added anywhere in the 
    # original document
    LET signNode = doc2.getDocumentElement() # Get Signature node
    # Import it into the original document
    LET node = doc.importNode(signNode,true) 
    # Retrieve the original document root node
    LET root = doc.getDocumentElement() 
    
    # Append the signature node as last child of the original document
    CALL root.appendChild(node) 
    # Save document with enveloped signature back to disk
    CALL doc.setFeature("format-pretty-print",TRUE)
    CALL doc.save(rutaSemilla||"/Signature.xml")


  CATCH
    DISPLAY "Unable to create an enveloped signature :",status," ",sqlca.sqlerrm
  END TRY

END FUNCTION

FUNCTION validasemilla()
    DEFINE respuesta,codigo STRING,
           http_req com.HttpRequest,
           http_resp com.HTTPResponse


    LET http_req = com.HTTPRequest.Create(url_validasemilla)
    
    
    CALL http_req.setMethod("POST")
    CALL http_req.setCharset("UTF-8")
    CALL http_req.setHeader("accept","application/xml")
    CALL http_req.setMultipartType("form-data",NULL,NULL)
    CALL http_req.setConnectionTimeOut(10) 
    IF os.Path.exists(rutaSemilla||"/Signature.xml") THEN

       CALL http_req.setHeader("Content-Disposition", "form-data; name=\"xml\"; filename=\"Signature.xml\"")

     #   TRY
            CALL http_req.doFileRequest(rutaSemilla||"/Signature.xml")
     #   CATCH
            -- Intentar obtener la
                       

     #       RETURN 400, "NO OBTUVE RESPUESTA DEL SERICIO AL VALIDAR SEMILLA"
     #   END TRY

        -- Continuar con la ejecuciÃ³n normal si no se produjo una excepciÃ³n
        LET http_resp = http_req.getResponse()
        LET codigo = http_resp.getStatusCode()
        LET respuesta =  http_resp.getTextResponse()

        ELSE
           LET codigo=400
           LET respuesta='NO ENCONTRE EL FILE PARA VALIDAR SEMILLA'
        END IF
        
        RETURN codigo, respuesta

    
END FUNCTION
FUNCTION enviafiles(btoken,archivo)
    DEFINE respuesta,btoken,codigo,archivo,contenido,consultaResp,body STRING,
           http_req com.HttpRequest,
           http_resp com.HTTPResponse,
        okresp RECORD
            trackid,ERROR,mensaje STRING
        END RECORD
        DEFINE api tRespDGII
        DEFINE r   RECORD
           codigo INTEGER,
           estado STRING,
           mensajes DYNAMIC ARRAY OF RECORD
                        codigo STRING,
                        valor  STRING
                    END RECORD,
           encf STRING,
           secuenciaUtilizada BOOLEAN,
           hash STRING,
           fechaFirmaDigital STRING,
           qrcodeurl STRING,
           trackId STRING
       END RECORD
       DEFINE dummy INTEGER
       DEFINE drespuesta consultaRespuesta
       
       
    LET btoken =" Bearer ",btoken

    LET http_req = com.HTTPRequest.Create(url_recepcion)

    CALL http_req.setMethod("POST")
    CALL http_req.setCharset("UTF-8")
    CALL http_req.setHeader("accept","application/json")
    CALL http_req.setHeader("Authorization",btoken)
    CALL http_req.setConnectionTimeOut(10)
    CALL http_req.setMultipartType("form-data",NULL,NULL)

    # "form-data; name=\"xml\"; filename=\"naceSignature.xml\""
    
    IF os.Path.exists(archivo) THEN
        DISPLAY "archivo a enviar: ",archivo," url ",url_recepcion
          LET contenido = "form-data; name=\"xml\"; filename=",os.path.basename(archivo)
       #   DISPLAY "contenido: ",contenido
          #    CALL http_req.setHeader("Content-Disposition", "form-data; name=\"xml\"; filename=\"131880681E310000000001.xml\"")

          CALL http_req.setHeader("Content-Disposition", contenido CLIPPED)
        
        CALL http_req.doFileRequest(archivo)

        TRY
           LET http_resp= http_req.getResponse()
           LET body = http_resp.getTextResponse()
        
           LET codigo = http_resp.getStatusCode()
           CALL parse_dgii_response(body) RETURNING api.*
        CATCH
            LET api.estado ='NO RESPUESTA'
            LET api.codigo = http_resp.getStatusCode()
            LET api.mensajes[1].codigo=http_resp.getStatusCode()
            LET api.mensajes[1].valor='LA DGII NO RESPONDIO'
        END TRY
        IF api.estado IS NULL OR api.estado = "" THEN
           IF api.mensajes[1].codigo IS NOT NULL AND api.mensajes.getLength() > 0 THEN
              LET api.estado = "Rechazado"
              IF api.codigo IS NULL THEN LET api.codigo = 2 END IF
        #   ELSE
        #      LET api.estado = "Procesando"
           END IF
        END IF
        
       IF http_resp.getStatusCode() != 200 THEN
         DISPLAY "error: ",body

         RETURN http_resp.getStatusCode(), util.JSON.stringify(api)
    
      END IF
      
         IF (api.hash IS NULL OR api.hash = "") OR (api.qrcodeurl IS NULL OR api.qrcodeurl = "") THEN
DISPLAY "del body: ",body
              TRY

                  CALL util.JSON.parse(body,drespuesta)
                  DISPLAY "drespuesta: ",drespuesta.estado
                  IF drespuesta.estado IS NULL OR drespuesta.estado = '' THEN
                      CALL consultaResultado(btoken, body)
                       RETURNING dummy, consultaResp
                   ELSE
                      LET api.estado = drespuesta.estado
                      LET api.codigo = drespuesta.codigo

                      RETURN 200,util.JSON.stringify(api)
                   END IF
                   
                  TRY 
                     CALL util.JSON.parse(consultaResp,drespuesta)
                      LET api.codigo = drespuesta.codigo
                      LET api.encf =   drespuesta.encf
                      LET api.estado = drespuesta.estado
                      LET api.secuenciaUtilizada = drespuesta.secuenciaUtilizada
                      LET api.mensajes = drespuesta.mensajes
                      DISPLAY "codigo try: ",api.codigo
                      DISPLAY "ecf try: ",api.encf
                      DISPLAY "estado try: ",api.estado
                      DISPLAY "secuencia try: ",api.secuenciaUtilizada
                      DISPLAY "mensaje try: ",api.mensajes[1].codigo

                  CATCH
                      CALL util.JSON.parse(consultaResp,dgiimensaje)
                      LET api.codigo = dgiimensaje.codigo
                      LET api.encf =   dgiimensaje.encf
                      LET api.estado = dgiimensaje.estado
                      LET api.secuenciaUtilizada = dgiimensaje.secuenciaUtilizada
                      
                      
                      DISPLAY "codigo catch: ",api.codigo
                      DISPLAY "ecf catch: ",api.encf
                      DISPLAY "estado catch: ",api.estado
                      DISPLAY "secuencia catch: ",api.secuenciaUtilizada
                
                  
                  END TRY      
                  LET api.codigo = drespuesta.codigo
                  LET api.encf =   drespuesta.encf
                  LET api.estado = drespuesta.estado
                  LET api.secuenciaUtilizada = drespuesta.secuenciaUtilizada
                  LET api.mensajes = drespuesta.mensajes
                  DISPLAY "codigo try: ",api.codigo
                  DISPLAY "ecf try: ",api.encf
                  DISPLAY "estado try: ",api.estado
                  DISPLAY "secuencia try: ",api.secuenciaUtilizada
                  DISPLAY "mensaje try: ",api.mensajes[1].codigo
                  
              CATCH
                  CALL consultaResultado(btoken, util.JSON.stringify(api))
                       RETURNING dummy, consultaResp

                       DISPLAY "segundo try: ",consultaResp
                     TRY  
                        CALL UTIL.JSON.parse(consultaResp,drespuesta)
                        DISPLAY "tercer try: ",drespuesta.*
                     CATCH
                     END TRY
                         LET api.codigo = drespuesta.codigo
                         LET api.encf = drespuesta.encf
                         LET api.estado = drespuesta.estado
                         LET api.fechaFirmaDigital = drespuesta.fechaRecepcion
                         LET api.trackId = drespuesta.trackid
                         LET api.secuenciaUtilizada = drespuesta.secuenciaUtilizada
                         DISPLAY "ultimo:",util.JSON.stringify(api)," dummy: ",dummy
                         
                  IF dummy = 200 AND consultaResp <> "" THEN
                  
                     RETURN 200, util.JSON.stringify(api)
                  END IF   
              END TRY
              
       END IF
       ELSE
         LET api.codigo=401
         LET api.estado = "INPROG"
         LET api.mensajes[1].valor='NO ENCOENTRE EL FILE A ENVIAR'
         RETURN 401, util.JSON.stringify(api)
     END IF
     RETURN http_resp.getStatusCode(), util.JSON.stringify(api)
END FUNCTION

FUNCTION consultaResultado(ctoken,data)
   DEFINE data,ctoken,mensaje_dgii,message_err STRING

   
    DEFINE crespuesta STRING,
           http_req com.HttpRequest,
           http_resp com.HTTPResponse
    
   DEFINE dtrackid RECORD
     trackId,error,mensaje STRING
   END RECORD
   
DISPLAY "en consulta trackid:",data
   TRY
      CALL util.JSON.parse(data,dtrackid)
      
   CATCH
      TRY
       CALL util.JSON.parse(data,dgiimensaje)
       CATCH
       CALL util.JSON.parse(data,dtrackid)
       DISPLAY "en consulta la dgiimensaje: ",dtrackid.*
       IF dgiimensaje.estado IS NOT NULL THEN
          RETURN 200,data 
       END IF
       END TRY
   END TRY
    
    LET url_consulta = url_consulta CLIPPED,"?TrackId=",dtrackid.trackid CLIPPED

    LET http_req = com.HTTPRequest.Create(url_consulta)
    
    CALL http_req.setMethod("GET")
    CALL http_req.setCharset("UTF-8")
    CALL http_req.setConnectionTimeOut(10)
    CALL http_req.setHeader("accept","application/json")
    CALL http_req.setHeader("Authorization",ctoken)
    CALL http_req.doRequest()

    LET http_resp= http_req.getResponse()
    LET crespuesta = http_resp.getTextResponse()
    
    TRY
      
    
       LET mensaje_dgii = "Trackid: ", dtrackid.trackid CLIPPED," respuesta: ",crespuesta, " code: ",http_resp.getStatusCode()

     CATCH
        LET crespuesta = 'Servicio no responde, no consulta'
          LET mensaje2.dgii=crespuesta
    
          LET data1 = util.JSON.stringify(mensaje2)
        

          RETURN 400,data1
     END TRY   

   DISPLAY "mensaje crespuesta: ",crespuesta

   RETURN http_resp.getStatusCode(),crespuesta
   
END FUNCTION
FUNCTION gettoken()
DEFINE i, l INTEGER
   DEFINE r om.XmlReader 
   DEFINE e,tok String 
   DEFINE a om.SaxAttributes 
  # DISPLAY "filexml: ",filexml
   LET r = om.XmlReader.createFileReader(rutaSemilla||"/RespuestaValida.xml")
   LET l = 0
   LET e = r.read()

   WHILE e IS NOT NULL
     CASE e 
       WHEN "StartDocument"
        # DISPLAY "StartDocument:"
       WHEN "StartElement"
         LET l=l+1
      #   DISPLAY l SPACES, "StartElement:", r.getTagName()
         LET a = r.getAttributes()
         FOR i=1 to a.getLength()
           IF a.getName(i) = "token" THEN
         #  DISPLAY l SPACES,"  ",
         #    a.getName(i)," = ",
          #   a.getValueByIndex(i)
          END IF   
         END FOR
       WHEN "Characters"
         
       
         IF r.getTagName() = "token" THEN
            LET tok = r.getCharacters()
          #  DISPLAY "token dentro de gettoken: ",tok
            EXIT CASE
         END IF
       WHEN "SkippedEntity"
        # DISPLAY "Entity:'",r.skippedEntity(),"'"
       WHEN "EndElement"
        # DISPLAY l SPACES, "EndElement:", r.getTagName()
         LET l=l-1
       WHEN "EndDocument"
        # DISPLAY "EndDocument:"
       OTHERWISE
       #  DISPLAY "Invalid event: ",e 
     END CASE
     LET e=r.read()
   END WHILE
   RETURN tok
END FUNCTION



FUNCTION gethash(envfile)
DEFINE i, l INTEGER
   DEFINE r om.XmlReader 
   DEFINE e,envfile STRING,
          phash VARCHAR(6),
          pfechafirmadigital VARCHAR(50),
          facturainterna INT
   DEFINE a om.SaxAttributes 
   DISPLAY "filexml: ",envfile
   LET r = om.XmlReader.createFileReader(envfile)
   LET l = 0
   LET e = r.read()

   WHILE e IS NOT NULL
     CASE e 
       WHEN "StartDocument"
        # DISPLAY "StartDocument:"
       WHEN "StartElement"
         LET l=l+1
         #DISPLAY l SPACES, "StartElement:", r.getTagName()
         LET a = r.getAttributes()
         FOR i=1 to a.getLength()
           IF a.getName(i) = "SignatureValue" THEN
           LET phash = r.getCharacters()
           
         #  DISPLAY l SPACES,"  ",
         #    a.getName(i)," = ",
          #   a.getValueByIndex(i)
          END IF   
         END FOR
       WHEN "Characters"
         
     
         IF r.getTagName() = "SignatureValue" THEN
            LET phash = r.getCharacters()
          #  DISPLAY "token dentro de gettoken: ",tok
            EXIT CASE
         END IF
         IF r.getTagName() = "FechaHoraFirma" THEN
            LET pfechafirmadigital = r.getCharacters()
          #  DISPLAY "token dentro de gettoken: ",tok
            EXIT CASE
         END IF
           IF r.getTagName() = "NumeroFacturaInterna" THEN
            LET facturainterna = r.getCharacters()
            DISPLAY "factura interna: ",facturainterna
            EXIT CASE
         END IF
         
       WHEN "SkippedEntity"
        # DISPLAY "Entity:'",r.skippedEntity(),"'"
       WHEN "EndElement"
        # DISPLAY l SPACES, "EndElement:", r.getTagName()
         LET l=l-1
       WHEN "EndDocument"
        # DISPLAY "EndDocument:"
       OTHERWISE
        # DISPLAY "Invalid event: ",e 
     END CASE
     LET e=r.read()
   END WHILE

   RETURN phash,pfechafirmadigital,facturainterna
END FUNCTION

FUNCTION buscatoken()
   
    DEFINE respuesta STRING,
           http_req com.HttpRequest,
           http_resp com.HTTPResponse
    
    #SELECT a.urltoken INTO url FROM companias a
#"https://ecf.dgii.gov.do/testecf/autenticacion/api/autenticacion/semilla"
#"https://ecf.dgii.gov.do/CerteCF/Autenticacion/api/Autenticacion/Semilla"

    DISPLAY "url semilla: ",url_semilla
    LET http_req = com.HTTPRequest.Create(url_semilla)

    CALL http_req.setMethod("GET")
    CALL http_req.setCharset("UTF-8")
    CALL http_req.setHeader("accept","application/xml")
 #   CALL http_req.setConnectionTimeOut(10)

    TRY
       CALL http_req.doRequest()
       LET http_resp= http_req.getResponse()
       LET respuesta = http_resp.getTextResponse()
       
    CATCH
       LET respuesta = 'No pude conseguir el token'
       RETURN 400,respuesta
    END TRY
    
  #DISPLAY "cod token ",http_resp.getTextResponse()," ",http_resp.getStatusCode()
      # IF http_resp.getStatusCode() != 200 THEN
      #   RETURN http_resp.getStatusCode(), http_resp.getTextResponse()
      # END IF

      DISPLAY "busca token: ",respuesta
       
       RETURN http_resp.getStatusCode(),respuesta
END FUNCTION
FUNCTION urls(xambiente,ptipoRecepcion)
 DEFINE xambiente,ptipoRecepcion STRING
    DISPLAY "recepcion",xambiente
 IF xambiente = "produccion" THEN
     
     IF ptipoRecepcion = "normal" THEN
        LET url_recepcion         ="https://ecf.dgii.gov.do/ecf/Recepcion/api/FacturasElectronicas"
     ELSE
         IF ptipoRecepcion = 'consumo' THEN
            LET url_recepcion         ="https://ecf.dgii.gov.do/ecf/Recepcion/api/FacturasElectronicas"
         END IF
     END IF

     IF ptipoRecepcion = 'normal32' THEN
        LET url_recepcion         ="https://fc.dgii.gov.do/ecf/RecepcionFC/api/Recepcion/ecf"
     END IF
     
     LET url_semilla           ="https://ecf.dgii.gov.do/ecf/autenticacion/api/autenticacion/semilla"
     LET url_validasemilla     ="https://ecf.dgii.gov.do/ecf/Autenticacion/api/Autenticacion/ValidarSemilla"
     LET url_consulta           = "https://ecf.dgii.gov.do/ecf/ConsultaResultado/api/consultas/estado"
     LET url_anulacion          = "https://ecf.dgii.gov.do/eCF/anulacionrangos/api/operaciones/anularRango"
     
 END IF


 IF xambiente = "certificacion" THEN
     DISPLAY "ambiente2", xambiente
     IF ptipoRecepcion = "normal" THEN
        LET url_recepcion         ="https://ecf.dgii.gov.do/CerteCF/Recepcion/api/FacturasElectronicas"
     ELSE
         IF ptipoRecepcion = 'consumo' THEN
            LET url_recepcion         ="https://ecf.dgii.gov.do/CerteCF/Recepcion/api/FacturasElectronicas"
         END IF
     END IF

     IF ptipoRecepcion = 'normal32' THEN
        LET url_recepcion         ="https://fc.dgii.gov.do/CerteCF/RecepcionFC/api/Recepcion/ecf"
     END IF
     
     LET url_semilla           ="https://ecf.dgii.gov.do/CerteCF/autenticacion/api/autenticacion/semilla"
     LET url_validasemilla     ="https://ecf.dgii.gov.do/CerteCF/Autenticacion/api/Autenticacion/ValidarSemilla"
     LET url_consulta           = "https://ecf.dgii.gov.do/CerteCF/ConsultaResultado/api/consultas/estado"
     
 END IF

 IF xambiente = "test" THEN
     
     IF ptipoRecepcion = "normal" THEN
        LET url_recepcion         ="https://ecf.dgii.gov.do/TesteCF/Recepcion/api/FacturasElectronicas"
        
     ELSE
        IF ptipoRecepcion = 'consumo' THEN
           LET url_recepcion         ="https://ecf.dgii.gov.do/TesteCF/Recepcion/api/FacturasElectronicas"
        END IF
     END IF

     IF ptipoRecepcion = 'normal32' THEN
        LET url_recepcion         ="https://fc.dgii.gov.do/TesteCF/RecepcionFC/api/Recepcion/ecf"
        
     END IF
     
     LET url_semilla           ="https://ecf.dgii.gov.do/TesteCF/autenticacion/api/autenticacion/semilla"
     LET url_validasemilla     ="https://ecf.dgii.gov.do/TesteCF/Autenticacion/api/Autenticacion/ValidarSemilla"
     LET url_consulta           = "https://ecf.dgii.gov.do/TesteCF/ConsultaResultado/api/consultas/estado"
     LET url_anulacion          = "https://ecf.dgii.gov.do/TesteCF/anulacionrangos/api/operaciones/anularRango"
 END IF
 
 LET url_consulta_timbre          ="https://ecf.dgii.gov.do/TesteCF/consultatimbre"
# DISPLAY url_recepcion TO act_url
END FUNCTION
FUNCTION obtenerStatus(ctoken)
  DEFINE respuesta,btoken,codigo,archivo,contenido,consultaResp,ctoken STRING,
           http_req com.HttpRequest,
           http_resp com.HTTPResponse,
        xresp RECORD
             codigo,estado,mensajes,encf,secuenciaUtilizada STRING
          END RECORD 

          LET http_req = com.HttpRequest.Create("https://statusecf.dgii.gov.do/api/estatusservicios/obtenerestatus")
DISPLAY "ctoken: ",ctoken          
            CALL http_req.setMethod("GET")
            CALL http_req.setCharset("UTF-8")
            CALL http_req.setConnectionTimeOut(10)
            CALL http_req.setHeader("accept","application/json")
            CALL http_req.setHeader("Authorization",ctoken)
            CALL http_req.doRequest()
    


            LET http_resp= http_req.getResponse()
            LET respuesta = http_resp.getTextResponse()
            LET codigo = http_resp.getStatusCode()
            
        DISPLAY "respuesta: ",respuesta  ,"codigo ",codigo  

END FUNCTION

FUNCTION getdatos(envfile)
DEFINE i, l INTEGER
   DEFINE r om.XmlReader 
   DEFINE e,envfile STRING,
   phash CHAR(6),
         RNC_EMISOR VARCHAR(25),
         #factura master
NOMBRE_EMISOR VARCHAR(100),
RNC_COMPRADOR VARCHAR(25),
NOMBRE_COMPRADOR VARCHAR(100),
TIPOECF VARCHAR(2),
ENCF VARCHAR(13),
MONTOGRABADOTOTAL DEC(16,2),
MONTOGRABADOI1 DEC(16,2),
MONTOGRABADOI3 DEC(16,2),
ITBIS1 DEC(16,2),
TOTALITBIS DEC(16,2),
TOTALITBIS1 DEC(16,2),
MONTOTOTAL DEC(16,2),
#detalle factura
INDICADORFACTURACION VARCHAR(1),
NOMBREITEM VARCHAR(80),
IndicadorBienoServicio VARCHAR(1),
CantidadItem DEC(16,2),
PrecioUnitarioItem DEC(16,2),
MontoItem  DEC(16,2),
          pfechafirmadigital VARCHAR(50),
          facturainterna CHAR(50)
   DEFINE a om.SaxAttributes 
    DEFINE data RECORD
     usuario    VARCHAR(50),
     clave      VARCHAR(50),
     rnc        VARCHAR(11),
     tipo_documento SMALLINT
   END RECORD,
   inser VARCHAR(200)
   DISPLAY "filexmldatos: ",envfile

 
   
   LET r = om.XmlReader.createFileReader(envfile)
   LET l = 0
   LET e = r.read()

   WHILE e IS NOT NULL
     CASE e 
       WHEN "StartDocument"
        # DISPLAY "StartDocument:"
       WHEN "StartElement"
         LET l=l+1
         #DISPLAY l SPACES, "StartElement:", r.getTagName()
         LET a = r.getAttributes()
         FOR i=1 to a.getLength()
           IF a.getName(i) = "SignatureValue" THEN
           LET phash = r.getCharacters()
         
         #  DISPLAY l SPACES,"  ",
         #    a.getName(i)," = ",
          #   a.getValueByIndex(i)
          END IF   
         END FOR
       WHEN "Characters"
         
     #Factura Master
         IF r.getTagName() = "eNCF" THEN
            LET ENCF = r.getCharacters()
       
         
          #  DISPLAY "token dentro de gettoken: ",tok
            EXIT CASE
         END IF
           IF r.getTagName() = "NumeroFacturaInterna" THEN
            LET facturainterna = r.getCharacters()
       
         
          #  DISPLAY "token dentro de gettoken: ",tok
            EXIT CASE
         END IF
         IF r.getTagName() = "TipoeCF" THEN
            LET TIPOECF = r.getCharacters()
            
          #  DISPLAY "token dentro de gettoken: ",tok
            EXIT CASE
         END IF
           IF r.getTagName() = "RNCEmisor" THEN
            LET RNC_EMISOR = r.getCharacters()
            
            EXIT CASE
         END IF
           IF r.getTagName() = "NombreComercial" THEN
            LET NOMBRE_EMISOR = r.getCharacters()
            
            EXIT CASE
         END IF
           IF r.getTagName() = "RNCComprador" THEN
            LET RNC_COMPRADOR = r.getCharacters()
             
            EXIT CASE
         END IF
           IF r.getTagName() = "RazonSocialComprador" THEN
            LET NOMBRE_COMPRADOR = r.getCharacters()
            
            EXIT CASE
         END IF
           IF r.getTagName() = "MontoGravadoTotal" THEN
            LET MONTOGRABADOTOTAL = r.getCharacters()
            
            EXIT CASE
         END IF
           IF r.getTagName() = "MontoGravadoI1" THEN
            LET MONTOGRABADOI1 = r.getCharacters()
           
            EXIT CASE
         END IF
           IF r.getTagName() = "MontoGravadoI3" THEN
            LET MONTOGRABADOI3 = r.getCharacters()
            
            EXIT CASE
         END IF
           IF r.getTagName() = "ITBIS1" THEN
            LET ITBIS1 = r.getCharacters()
           
            EXIT CASE
         END IF
           IF r.getTagName() = "TotalITBIS" THEN
            LET TOTALITBIS = r.getCharacters()
            
            EXIT CASE
         END IF
           IF r.getTagName() = "TotalITBIS1" THEN
            LET TOTALITBIS1 = r.getCharacters()
           
            EXIT CASE
         END IF
           IF r.getTagName() = "MontoTotal" THEN
            LET MONTOTOTAL = r.getCharacters()
            
            EXIT CASE
         END IF
         # Facturas Detalle
            IF r.getTagName() = "IndicadorFacturacion" THEN
            LET INDICADORFACTURACION = r.getCharacters()
          
            EXIT CASE
         END IF
            IF r.getTagName() = "NombreItem" THEN
            LET NOMBREITEM = r.getCharacters()
           
            EXIT CASE
         END IF
            IF r.getTagName() = "IndicadorBienoServicio" THEN
            LET IndicadorBienoServicio = r.getCharacters()
            
            EXIT CASE
         END IF
            IF r.getTagName() = "CantidadItem" THEN
            LET CantidadItem = r.getCharacters()
            
            EXIT CASE
         END IF
            IF r.getTagName() = "PrecioUnitarioItem" THEN
            LET PrecioUnitarioItem = r.getCharacters()
           
           
            EXIT CASE
         END IF
            IF r.getTagName() = "MontoItem" THEN
            LET MontoItem = r.getCharacters()
            
          
            EXIT CASE
         END IF 

       
       WHEN "SkippedEntity"
        # DISPLAY "Entity:'",r.skippedEntity(),"'"
       WHEN "EndElement"
        # DISPLAY l SPACES, "EndElement:", r.getTagName()
         LET l=l-1
       WHEN "EndDocument"
        # DISPLAY "EndDocument:"
       OTHERWISE
        # DISPLAY "Invalid event: ",e 
     END CASE
     LET e=r.read()
   END WHILE

   RETURN RNC_EMISOR,NOMBRE_EMISOR,RNC_COMPRADOR,NOMBRE_COMPRADOR,
TIPOECF,ENCF,MONTOGRABADOTOTAL,MONTOGRABADOI1,MONTOGRABADOI3,ITBIS1,TOTALITBIS,TOTALITBIS1,MONTOTOTAL,
INDICADORFACTURACION,NOMBREITEM,IndicadorBienoServicio,CantidadItem,PrecioUnitarioItem,MontoItem,facturainterna
END FUNCTION

FUNCTION parse_dgii_response(raw STRING)
  DEFINE s    STRING,
         resp tRespDGII
    DEFINE w RECORD
       data1 tRespDGII
     END RECORD
      -- Último intento: levantar sólo los campos conocidos si vienen sueltos
        DEFINE m RECORD
          codigo  INTEGER,
          estado  STRING,
          encf    STRING,
          hash    STRING,
          qrcodeurl STRING,
          fechaFirmaDigital STRING
        END RECORD

  LET s = raw.trim()

  IF s IS NULL OR s = "" THEN
     RETURN resp.*
  END IF

  -- Si la raíz es un arreglo, envuélvelo para mapearlo a RESP.mensajes
  IF s.subString(1,1) = "[" THEN
     LET s = '{"mensajes":' || s || '}'
  END IF

  TRY
     CALL util.JSON.parse(s, resp)

     RETURN resp.*
  CATCH
     -- Algunos endpoints devuelven dentro de "data1" u otro contenedor.
 
     TRY
        CALL util.JSON.parse(s, w)
        LET resp = w.data1

        RETURN resp.*
     CATCH
  
        TRY
           CALL util.JSON.parse(s, m)
           LET resp.codigo            = m.codigo
           LET resp.estado            = m.estado
           LET resp.encf              = m.encf
           LET resp.hash              = m.hash
           LET resp.qrcodeurl         = m.qrcodeurl
           LET resp.fechaFirmaDigital = m.fechaFirmaDigital
           
           RETURN resp.*
        CATCH
           -- Si nada funcionó, deja 'resp' vacío: que el llamador trate el raw
           RETURN resp.*
        END TRY
     END TRY
  END TRY
END FUNCTION
################################################################################
# anularEncf.4gl  -  NACE Servicios Multiples
# ------------------------------------------------------------------------------
# Endpoint de ANULACION DE RANGOS de e-NCF (formato ANECF v1.0 DGII).
#
# El cliente (FacilSys Salud u otro) construye el XML ANECF ya estructurado y lo
# POSTea a  /fe/v1/anular . NACE valida minimo, guarda el original, lo FIRMA con
# la MISMA rutina certificada (firmadocumento) y lo TRANSMITE a la DGII
# (url_anulacion / anularRango). La respuesta de la DGII se devuelve al cliente
# y se persiste para auditoria.
#
# NO se reimplementa firma ni token: se reutiliza procesoEncf() con la operacion
# 'anular', que comparte todo el flujo de autenticacion y firma con el e-CF y
# solo bifurca el POST final hacia url_anulacion.
#
# A diferencia del e-CF, el ANECF NO lleva un solo eNCF ni requiere QR/hash:
# anula RANGOS. La respuesta de la DGII trae codigo/estado/mensajes/trackId.
################################################################################


#===============================================================================
# enviaAnulacion()
# Clon de enviafiles() pero apuntando a url_anulacion (anularRango). Mismo POST
# multipart form-data + Bearer token. Parseo de respuesta mas liviano: la
# anulacion de rangos no devuelve encf ni qr, solo codigo/estado/mensajes.
#
# Nota: url_anulacion es una variable de modulo definida en procesoEncf.4gl y
# poblada por urls(). Este .4gl debe compilarse junto a procesoEncf.4gl para
# compartir esa definicion (o expon url_anulacion via un getter si prefieres
# mantener los modulos totalmente separados).
#===============================================================================
FUNCTION enviaAnulacion(btoken, archivo)
    DEFINE btoken, archivo, contenido, body STRING,
           http_req  com.HttpRequest,
           http_resp com.HttpResponse
    DEFINE err RECORD
               codigo, estado, mensaje STRING
           END RECORD

    CALL STARTLOG("anular.txt")

    IF NOT os.Path.exists(archivo) THEN
        LET err.codigo  = "401"
        LET err.estado  = "ERROR"
        LET err.mensaje = "NO ENCONTRE EL FILE ANECF A ENVIAR"
        RETURN 401, util.JSON.stringify(err)
    END IF

    LET btoken = " Bearer ", btoken

    LET http_req = com.HttpRequest.Create(url_anulacion)
    CALL http_req.setMethod("POST")
    CALL http_req.setCharset("UTF-8")
    CALL http_req.setHeader("accept", "application/json")
    CALL http_req.setHeader("Authorization", btoken)
    CALL http_req.setConnectionTimeOut(15)
    CALL http_req.setMultipartType("form-data", NULL, NULL)

    LET contenido = "form-data; name=\"xml\"; filename=", os.Path.baseName(archivo)
    CALL http_req.setHeader("Content-Disposition", contenido CLIPPED)

    DISPLAY "ANECF a enviar: ", archivo, " url ", url_anulacion
    CALL http_req.doFileRequest(archivo)

    TRY
        LET http_resp = http_req.getResponse()
        LET body      = http_resp.getTextResponse()
        DISPLAY "respuesta anularRango: ", body
        # Pasar el JSON nativo de la DGII TAL CUAL (no doble-codificar), mismo
        # criterio que recepcion(). La forma varia entre aceptado y rechazado
        # (rechazo XSD: {rnc,codigo,nombre,mensajes[]}), asi que no la encasillo
        # en un RECORD: el cliente (FacilSys Salud) interpreta codigo/mensajes.
        RETURN http_resp.getStatusCode(), body
    CATCH
        LET err.codigo  = "502"
        LET err.estado  = "SIN RESPUESTA"
        LET err.mensaje = "LA DGII NO RESPONDIO"
        RETURN 502, util.JSON.stringify(err)
    END TRY
END FUNCTION


#===============================================================================
# getAnecfEmisor()
# Extrae RncEmisor y CantidadeNCFAnulados (total del encabezado) del ANECF,
# para resolver ambiente (buscaAmbiente) y validar titularidad.
#
# Usa el MISMO idioma SAX que getdatos()/gettoken()/gethash(): recorre eventos
# con om.XmlReader y en "Characters" toma r.getCharacters() segun r.getTagName().
# (getChildNodeValue no existe en xml.DomNode; por eso el error del IDE.)
#
# Tags case-sensitive del formato ANECF: <RncEmisor>, <CantidadeNCFAnulados>.
# CantidadeNCFAnulados aparece varias veces (encabezado + por linea); tomamos
# la PRIMERA, que es el total del encabezado.
#===============================================================================
FUNCTION getAnecfEmisor(pfile)
    DEFINE pfile, rnc, cantidad, e STRING,
           r om.XmlReader,
           gotCantidad BOOLEAN

    LET gotCantidad = FALSE
    TRY
        LET r = om.XmlReader.createFileReader(pfile)
    CATCH
        RETURN NULL, NULL
    END TRY

    LET e = r.read()
    WHILE e IS NOT NULL
        CASE e
            WHEN "Characters"
                IF r.getTagName() = "RncEmisor" THEN
                    LET rnc = r.getCharacters()
                    EXIT CASE
                END IF
                IF r.getTagName() = "CantidadeNCFAnulados" AND NOT gotCantidad THEN
                    LET cantidad    = r.getCharacters()
                    LET gotCantidad = TRUE
                    EXIT CASE
                END IF
        END CASE
        LET e = r.read()
    END WHILE

    RETURN rnc, cantidad
END FUNCTION


#===============================================================================
# anular()
# Handler REST. Espejo de recepcion() pero para ANECF:
#   1) Lee el XML ANECF del request (multipart, como recepcion).
#   2) Extrae RncEmisor -> resuelve ambiente y valida contra DATA_RNC.
#   3) Guarda el original.
#   4) Llama procesoEncf con operacion 'anular' (firma + envio a url_anulacion).
#   5) Persiste la respuesta para auditoria y la devuelve.
#
# OJO: el ANECF NO se le inyecta FechaHoraFirma (eso es del e-CF). Su encabezado
# ya trae FechaHoraAnulacioneNCF puesto por el cliente. No llamar
# add_fecha_hora_firma_str aqui.
#===============================================================================
FUNCTION anular(req, url)
    DEFINE req  com.HttpServiceRequest,
           url, cmd, tmpfile, filexml, rnc_e, rnc_comp,
           cantidad, ambiente, tiporecepcion, xoperacion,
           krespuesta, xhash, fileFirmado, mensaje4, data1, sello STRING,
           docu  xml.DomDocument,
           fsello DATETIME YEAR TO SECOND,
           rcode, xsucid, xbodega INT

    CALL STARTLOG("anular.txt")

    LET rnc_comp = fgl_getenv("DATA_RNC")
    LET tmpfile  = fgl_getenv("RUTA_XML_TMP")
    # Reutilizamos la carpeta de originales del e-CF; si prefieres separar
    # la evidencia de anulaciones, define RUTA_XML_ANULACIONES y usala aqui.
    LET filexml  = fgl_getenv("RUTA_XML_ORIGINALES")

    # 1) Leer el ANECF del request
    LET docu = xml.DomDocument.Create()
    CALL docu.setFeature("whitespace-in-element-content", FALSE)
    LET cmd = req.readFileRequest()
    TRY
        CALL docu.load(cmd)
    CATCH
        LET mensaje4 = '{ "error": { "code":"invalid_xml", "message":"El ANECF no es un XML valido" } }'
        RETURN 400, mensaje4
    END TRY

    # sello unico del lote de anulacion (no hay un eNCF unico que anule)
    LET fsello = CURRENT
    LET sello  = util.Datetime.format(fsello, "%Y%m%d%H%M%S")
    LET tmpfile = tmpfile CLIPPED, "/", os.Path.baseName(cmd), ".xml"
    CALL docu.save(tmpfile)

    # 2) RncEmisor -> ambiente + validacion de titularidad
    CALL getAnecfEmisor(tmpfile) RETURNING rnc_e, cantidad
    IF rnc_e IS NULL OR rnc_e = "" THEN
        LET mensaje4 = '{ "error": { "code":"missing_rnc", "message":"El ANECF no contiene RncEmisor" } }'
        RETURN 400, mensaje4
    END IF
    IF rnc_e <> rnc_comp THEN
        LET mensaje4 = '{ "error": { "code":"invalid_client", "message":"Cliente invalido, no se puede firmar el ANECF" } }'
        RETURN 401, mensaje4
    END IF

    LET ambiente = NULL
    CALL buscaAmbiente(rnc_e) RETURNING ambiente
    IF ambiente IS NULL THEN
        LET mensaje4 = '{ "error": { "code":"invalid_ambiente", "message":"Ambiente no configurado para el RNC" } }'
        RETURN 423, mensaje4
    END IF

    # 3) Guardar original con nombre de lote: RNC + ANECF + sello
    LET filexml = filexml CLIPPED, "/", rnc_e CLIPPED, "ANECF", sello CLIPPED, ".xml"
    CALL docu.save(filexml)

    # 4) Firmar + transmitir via procesoEncf con operacion 'anular'
    #    tipoEncf = 'AN' (cualquier valor != '32') para que firmadocumento use
    #    la carpeta de firmados normal, no la de FC.
    LET xoperacion    = 'anular'
    LET tiporecepcion = 'anular'
    LET krespuesta    = 'NO TIENE RESPUESTA'
    LET xsucid = 1
    LET xbodega = 1

    TRY
        CALL procesoEncf(filexml, ambiente, tiporecepcion,
                         xsucid, xbodega, xoperacion, krespuesta, 'AN')
            RETURNING xhash, krespuesta, rcode, fileFirmado
    CATCH
        LET mensaje4 = '{ "error": { "code":"sign_send_error", "message":"Fallo firma o transmision del ANECF" } }'
        RETURN 500, mensaje4
    END TRY

    LET data1 = krespuesta

    # 5) Auditoria. Reutiliza tu tabla de bitacora de e-CF o crea una de
    #    anulaciones (RncEmisor, cantidad, trackId, estado, fecha, xmlFirmado).
    #    CALL persist_anulacion(rnc_e, cantidad, sello, fileFirmado, data1)  # <-- INTEGRAR

    RETURN rcode, data1
END FUNCTION
