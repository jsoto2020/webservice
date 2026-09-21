IMPORT util
IMPORT com
IMPORT os
IMPORT XML 
CONSTANT ERR_METHOD         = "Method not supported"

TYPE TYP_status RECORD
        code ,
        message STRING
    END RECORD
    DEFINE cmd1 ,original1 string
TYPE reqInfoTyp RECORD
    method      STRING,
    ctype       STRING,     # check the Content-Type
    informat    STRING,     # short word for Content Type 
    caccept     STRING,     # check which format the client accepts
    outformat   STRING,     # short word for Accept
    path        STRING,
    query       STRING,     # the query string
    items       DYNAMIC ARRAY OF RECORD
        name STRING,
        value STRING
    END RECORD
END RECORD
DEFINE  doc xml.DomDocument
DEFINE m_reqInfo reqInfoTyp
DEFINE err TYP_status,ohash,scope string

MAIN
 DEFINE ret,ttl_minutes INTEGER
  DEFINE req com.HttpServiceRequest
  DEFINE method,url,acc,resp,xreq,data_rnc,mensaje,token,allow STRING
  
  
  DEFINE idx,rcode,codigo INT

  DEFINE stoken RECORD
     token,expira STRING
  END RECORD   

DEFER INTERRUPT

# Start the server
# Data del RNC
LET data_rnc = fgl_getenv("DATA_RNC")
LET mensaje = "NACE SERVICIOS MULTIPLES, SERVIDOR APIS ",data_rnc
DISPLAY "Starting server..."
LET allow = "HEAD, GET, POST"

# Starts the server on the port number specified by the FGLAPPSERVER environment variable
#  (EX: FGLAPPSERVER=8090)
 
CALL com.WebServiceEngine.Start()
DISPLAY "The server is listening."

# create the server
  WHILE TRUE
     TRY
          LET req = com.WebServiceEngine.GetHTTPServiceRequest(10)
          CALL getReqInfo(req)
          # Get the type of method
          LET method = m_reqInfo.method
          # Get the request path
          LET url = m_reqInfo.path
          # Get the output format
          LET acc = m_reqInfo.outformat

          DISPLAY "Processing request... ", method, " ", url
                             
          # parse the url, retrieve the operation and the operand
          DISPLAY method," metodo "

          CASE method
                  WHEN "GET"

                        IF url.getIndexOf("fe/v1/info",1) > 0 THEN
                            CALL docs_public_html() RETURNING mensaje
                            CALL send_html(req,mensaje)
                            
                           EXIT CASE
                        ELSE
                            LET resp = '{"error":{"code":"invalid_url","message":"La URL no es valida en Get fe/v1/info ' ||url CLIPPED || '"' || '} }'
                            CALL send_json_error(req,400,400,resp)
                                
                        END IF
                        EXIT CASE
                  WHEN "HEAD"
                        
                        
                        IF url.getIndexOf("/fe/info",1) > 0 THEN
                            LET mensaje = "Ok"
                            CALL send_html(req,mensaje)
                         EXIT CASE
                        END IF
                        LET resp = '{"error":{"code":"invalid_url","message":"La URL no es valida en Get Info"}}'
                        CALL send_json_error(req,400,400,resp)
                            
                        EXIT CASE
                  WHEN "POST"
                        
                         IF url.getIndexOf("/fe/v1/ecf",1) > 0 THEN
                             CALL handle_info(req) RETURNING rcode,resp
                            
                             IF rcode <> 200 THEN
                                CALL send_json_error(req,rcode,rcode,resp)
                                EXIT CASE
                             END IF
                            CALL recepcion(req,url) RETURNING rcode, resp
                        
                            CALL send_json_ok(req,resp)
                            EXIT CASE
                        END IF 
                        IF url.getIndexOf("/fe/v1/token",1) > 0 THEN
                           
                           LET scope = "fe:ecf"
                           LET ttl_minutes=1440
                          
                          TRY
                             
                             CALL issue_token(data_rnc, ttl_minutes, scope) RETURNING token, stoken.expira

                             IF token IS NULL OR token = "" THEN
                                LET resp = '{ "error": { "code":"invalid_token", "message":",stoken.expira " } }'
                                LET rcode=422
                                CALL send_json_error(req,rcode,rcode,resp)     
                             END IF
                             
                             LET resp = '{ "token":"', token, '", "expires_at_utc":"', stoken.expira, '", "scope":"', scope, '" }'
                             CALL send_json_ok(req,resp)

                          CATCH
                             LET rcode=500
                             LET resp = '{ "error": { "code":"server_error", "message":"Error generando token" } }'
                             CALL send_json_error(req,rcode,rcode,resp)  
                          END TRY

                          EXIT CASE
                            
                        END IF 
# PARA CERTIFICACION
                        IF url.getIndexOf("/fe/recepcion/api/ecf",1) > 0 THEN
    DISPLAY "LLEGO AQUI /fe/recepcion/api/ecf"
                            CALL recepcion(req,url) RETURNING rcode, resp
                            IF rcode <> 200 THEN
                                CALL send_json_error(req,rcode,rcode,resp)
                                EXIT CASE
                             END IF
                            CALL send_json_ok(req,resp)
                            EXIT CASE
                        END IF 
                        
                        IF url.getIndexOf("/aprobacioncomercial/api/ecf",1) > 0 THEN
                                
                                CALL aprobacion(req) RETURNING rcode, resp

                                IF rcode <> 200 THEN
                                   CALL send_json_error(req,rcode,rcode,resp)
                        
                                ELSE
                                   CALL send_json_ok(req,resp)      
                                END IF
                                
                                EXIT CASE
                                
                        END IF

                        IF url.getIndexOf("/buscarnc",1) > 0 THEN
                           LET xreq = req.readTextRequest()                              
                           CALL rnc(xreq) RETURNING rcode,resp
                           IF rcode <> 200 THEN
                              CALL send_json_error(req,rcode,rcode,resp)
                              
                           ELSE
                              CALL send_json_ok(req,resp)      
                           END IF
                           
                           EXIT CASE
                        END IF
--------------------------------------------------------------------------
                  OTHERWISE
                       LET err.code = "method_not_allowed"
                       LET err.message = SFMT("Método %1 no permitido. Use: %2", method, allow)
                       LET resp = util.JSON.stringify(err)
                       CALL send_json_error(req,err.code,err.code,resp)
                       EXIT CASE
                        
          END CASE
     
    CATCH
         LET ret = status
         CASE ret
         WHEN -15565
             DISPLAY "Server process has been stopped by Ctrl-C"
             EXIT WHILE
         WHEN -15575
            DISPLAY "Server process has been disconnected by the GAS"
            EXIT WHILE
         OTHERWISE
             DISPLAY "[ERROR] " || ret
             EXIT WHILE
         END CASE
         IF int_flag<>0 THEN
              LET int_flag = 0
              EXIT WHILE
         END IF
    END TRY
END WHILE
END MAIN
FUNCTION getReqInfo(req)
  DEFINE req com.HTTPServiceRequest
  DEFINE str, val base.StringTokenizer
  DEFINE token STRING
  DEFINE i INT

  INITIALIZE m_reqInfo TO NULL

    LET m_reqInfo.ctype = getHeaderByName(req,"Content-Type")
    IF m_reqInfo.ctype.getIndexOf("/xml",1) THEN
        LET m_reqInfo.informat = "XML"
    ELSE 
        LET m_reqInfo.informat = "JSON"
    END IF
    LET m_reqInfo.caccept = getHeaderByName(req,"Accept")

    IF m_reqInfo.caccept.getIndexOf("/xml",1) THEN
       LET m_reqInfo.outformat = "XML"
    ELSE 
       LET m_reqInfo.outformat = "JSON"
    END IF

    TRY
        LET m_reqInfo.method = req.getMethod()
        CALL parseUrl(req.getUrl()) RETURNING m_reqInfo.path, m_reqInfo.query
    CATCH
         LET m_reqInfo.method='GET'
         
    END TRY
    LET str = base.StringTokenizer.create(m_reqInfo.query,"&")

    LET i=1
    CALL m_reqInfo.items.clear()
    WHILE str.hasMoreTokens()
        LET token = str.nextToken()
        LET val = base.StringTokenizer.create(token,"=")
        IF val.hasMoreTokens() THEN LET m_reqInfo.items[i].name = val.nextToken() END IF
        IF val.hasMoreTokens() THEN LET m_reqInfo.items[i].value = val.nextToken() END IF
        LET i=i+1
    END WHILE
END FUNCTION
FUNCTION getHeaderByName(areq,hname)
    DEFINE areq com.HTTPServiceRequest
    DEFINE hname STRING

    DEFINE aname STRING
    DEFINE iname STRING
    DEFINE i INT
    DEFINE n INT

    LET aname = hname.toLowerCase()
    TRY
    LET n = areq.getRequestHeaderCount()
    FOR i=1 TO n
        LET iname = areq.getRequestHeaderName(i)
        IF aname.equals(iname.toLowerCase()) THEN
            RETURN areq.getRequestHeaderValue(i)
        END IF
    END FOR
 CATCH
    RETURN NULL
    END TRY
   
    RETURN NULL
END FUNCTION
FUNCTION parseUrl(url)
    DEFINE url STRING
    DEFINE i INT

    LET i = url.getIndexOf("?",1)
    IF i = 0 THEN 
        RETURN url, NULL
    ELSE
        RETURN url.subString(1,i), url.subString(i+1,url.getLength())
    END IF
END FUNCTION
FUNCTION setError(s)
    DEFINE s STRING
    DISPLAY s
END FUNCTION