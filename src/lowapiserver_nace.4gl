IMPORT util
IMPORT com
IMPORT os
IMPORT XML
CONSTANT ERR_METHOD = "Method not supported"

TYPE TYP_status RECORD
    code, message STRING
END RECORD
DEFINE rnc_e STRING

DEFINE consultaData RECORD
    RNCEmisor, trackid, ultima_respuesta, idncf STRING
END RECORD

DEFINE dtrackid RECORD
    trackId, error, mensaje STRING
END RECORD

TYPE reqInfoTyp RECORD
    method STRING,
    ctype STRING, # check the Content-Type
    informat STRING, # short word for Content Type
    caccept STRING, # check which format the client accepts
    outformat STRING, # short word for Accept
    path STRING,
    query STRING, # the query string
    items DYNAMIC ARRAY OF RECORD
        name STRING,
        value STRING
    END RECORD
END RECORD
DEFINE doc xml.DomDocument
DEFINE m_reqInfo reqInfoTyp
DEFINE
    err TYP_status,
    xhash, scope, ambiente, tiporecepcion, s, filexml STRING

MAIN

    DEFINE ret, ttl_minutes INTEGER
    DEFINE req com.HttpServiceRequest
    DEFINE respo com.HttpResponse
    DEFINE method, url, acc, resp, xreq, data_rnc, mensaje, token, allow STRING

    DEFINE idx, rcode, codigo INT

    DEFINE stoken RECORD
        token, expira STRING
    END RECORD

    DEFER INTERRUPT
    CALL STARTLOG("api.txt")
# Start the server
# Data del RNC
    LET data_rnc = fgl_getenv("DATA_RNC")
    LET mensaje = "NACE SERVICIOS MULTIPLES, SERVIDOR APIS ", data_rnc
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
            DISPLAY method, " metodo "

            CASE method
                WHEN "OPTIONS"

                    IF url.getIndexOf("/fe/v1/consultatrackid", 1) > 0 THEN
                        CALL req.setResponseHeader(
                            "Access-Control-Allow-Origin", "*")
                        CALL req.setResponseHeader(
                            "Access-Control-Allow-Methods", "POST, OPTIONS")
                        CALL req.setResponseHeader(
                            "Access-Control-Allow-Headers",
                            "Content-Type, Authorization")
                        CALL req.setResponseHeader(
                            "Access-Control-Max-Age",
                            "86400") -- opcional, cache preflight
                        DISPLAY "OPTIONS CORS OK para consultatrackid"
                        EXIT CASE
                    END IF

                WHEN "GET"

                    IF url.getIndexOf("fe/v1/info", 1) > 0 THEN
                    DISPLAY "EN INFO:",url.trim()
                        CALL docs_public_html() RETURNING mensaje
                        CALL send_html(req, mensaje)

                        EXIT CASE
                    ELSE
                        LET resp =
                            '{"error":{"code":"invalid_url","message":"La URL no es valida en Get fe/v1/info '
                                    || url CLIPPED
                                || '"'
                                || '} }'
                        CALL send_json_error(req, 400, 400, resp)

                    END IF
                    EXIT CASE
                WHEN "HEAD"

                    IF url.getIndexOf("/fe/info", 1) > 0 THEN
                        LET mensaje = "Ok"
                        CALL send_html(req, mensaje)
                        EXIT CASE
                    END IF
                    LET resp =
                        '{"error":{"code":"invalid_url","message":"La URL no es valida en Get Info"}}'
                    CALL send_json_error(req, 400, 400, resp)

                    EXIT CASE
                WHEN "POST"
                    DISPLAY "url ahora: ", url.trim()
                    IF url.getIndexOf("/fe/v1/ecf", 1) > 0 THEN
                        CALL handle_info(req) RETURNING rcode, resp

                        IF rcode <> 200 THEN
                            CALL send_json_error(req, rcode, rcode, resp)
                            EXIT CASE
                        END IF
                        CALL recepcion(req, url) RETURNING rcode, resp

                        CALL send_json_ok(req, resp)
                        EXIT CASE
                    END IF
                    IF url.getIndexOf("/fe/v1/token", 1) > 0 THEN

                        LET scope = "fe:ecf"
                        LET ttl_minutes = 1440

                        TRY

                            CALL issue_token(
                                data_rnc, ttl_minutes, scope)
                                RETURNING token, stoken.expira

                            IF token IS NULL OR token = "" THEN
                                LET resp =
                                    '{ "error": { "code":"invalid_token", "message":",stoken.expira " } }'
                                LET rcode = 422
                                CALL send_json_error(req, rcode, rcode, resp)
                            END IF

                            LET resp =
                                '{ "token":"',
                                token,
                                '", "expires_at_utc":"',
                                stoken.expira,
                                '", "scope":"',
                                scope,
                                '" }'
                            DISPLAY "la respuesta: ", resp, "-", rcode
                            CALL send_json_ok(req, resp)

                        CATCH
                            LET rcode = 500
                            LET resp =
                                '{ "error": { "code":"server_error", "message":"Error generando token" } }'
                            CALL send_json_error(req, rcode, rcode, resp)
                        END TRY

                        EXIT CASE

                    END IF
                    ----------- CONSULTAR TRACKID ----------------------------------------------
                    IF url.getIndexOf("/fe/v1/consultatrackid", 1) > 0 THEN
                        CALL handle_info(req) RETURNING rcode, resp

                        IF rcode <> 200 THEN
                            DISPLAY "en POST: ", rcode
                            CALL send_json_error(req, rcode, rcode, resp)
                            EXIT CASE
                        END IF

                        LET s = req.readTextRequest()
                        DISPLAY "S: ", s
                        CALL util.JSON.parse(s, consultaData)
                        DISPLAY "ultimaRespuesta: ", consultaData.*
                        CALL buscaAmbiente(
                            consultaData.RNCEmisor)
                            RETURNING ambiente
                        DISPLAY "ambiente: ", ambiente
                        CALL buscaoperacion(
                            consultaData.idncf)
                            RETURNING tiporecepcion
                        DISPLAY "tipo recepcion: ", tiporecepcion
                        CALL procesoEncf(
                            'NO TIENE',
                            ambiente,
                            tiporecepcion,
                            '1',
                            '1',
                            'consultatrackid',
                            consultaData.ultima_respuesta,
                            consultaData.idncf.subString(2, 3))
                            RETURNING xhash, resp, codigo, filexml

                        DISPLAY "RESPUESTA: ",
                            xhash,
                            "-",
                            resp,
                            "-",
                            codigo,
                            "-",
                            filexml

                        CALL send_json_ok(req, resp)
                        EXIT CASE
                    END IF
#-----------------------------------------------------------------
# ESTOS CODIGOS ESTABAN EN EL lowapiserver.4gl al 25/03/2026
# LO COLOQUE en comentario por ahora para analizar el tema

{                    IF url.getIndexOf("/recepcion",1) > 0 THEN
                            DISPLAY "entre a ejecutar"
                            CALL recepcion(req,url) RETURNING rcode, resp
                            CALL req.sendTextResponse(rcode,"Respuesta",resp)
                            EXIT WHILE
                        ELSE
                        IF url.getIndexOf("/aprobacioncomercial",1) > 0 THEN
                            DISPLAY "Aprobacion Comercial"
                            CALL aprobacion(req) RETURNING rcode, resp
                            CALL req.sendTextResponse(rcode,"Respuesta",resp)
                            EXIT WHILE
                        ELSE
                         CALL req.sendTextResponse(400,"Respuesta","No se ha enviado correcto la URL")
                        END IF

                        END IF
}
                    # PARA CERTIFICACION
                    IF url.getIndexOf("/recepcion", 1) > 0 THEN
                        DISPLAY "LLEGO AQUI /fe/recepcion/api/ecf"
                        CALL recepcion(req, url) RETURNING rcode, resp
                        IF rcode <> 200 THEN
                            CALL send_json_error(req, rcode, rcode, resp)
                            EXIT CASE
                        END IF
                        CALL send_json_ok(req, resp)
                        EXIT CASE
                    END IF

                    IF url.getIndexOf("/aprobacioncomercial/api/ecf", 1)
                        > 0 THEN

                        CALL aprobacion(req) RETURNING rcode, resp

                        IF rcode <> 200 THEN
                            CALL send_json_error(req, rcode, rcode, resp)

                        ELSE
                            CALL send_json_ok(req, resp)
                        END IF

                        EXIT CASE

                    END IF

                    IF url.getIndexOf("/fe/v1/buscarnc", 1) > 0 THEN
                        LET xreq = req.readTextRequest()
                        DISPLAY "xdata: ",xreq
                        CALL rnc(xreq) RETURNING rcode, resp
                        IF rcode <> 200 THEN
                            CALL send_json_error(req, rcode, rcode, resp)

                        ELSE
                            CALL send_json_ok(req, resp)
                        END IF

                        EXIT CASE
                    END IF
                    IF url.getIndexOf("/fe/v1/anular", 1) > 0 THEN
                        CALL handle_info(req) RETURNING rcode, resp
                        IF rcode <> 200 THEN
                            CALL send_json_error(req, rcode, rcode, resp)
                            EXIT CASE
                        END IF
                        CALL anular(req, url) RETURNING rcode, resp
                        IF rcode <> 200 THEN
                            CALL send_json_error(req, rcode, rcode, resp)
                        ELSE
                            CALL send_json_ok(req, resp)
                        END IF
                        EXIT CASE
                    END IF
--------------------------------------------------------------------------
                OTHERWISE
                    LET err.code = "method_not_allowed"
                    LET err.message =
                        SFMT("M?todo %1 no permitido. Use: %2", method, allow)
                    LET resp = util.JSON.stringify(err)
                    CALL send_json_error(req, err.code, err.code, resp)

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
            IF int_flag <> 0 THEN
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

    LET m_reqInfo.ctype = getHeaderByName(req, "Content-Type")
    IF m_reqInfo.ctype.getIndexOf("/xml", 1) THEN
        LET m_reqInfo.informat = "XML"
    ELSE
        LET m_reqInfo.informat = "JSON"
    END IF
    LET m_reqInfo.caccept = getHeaderByName(req, "Accept")

    IF m_reqInfo.caccept.getIndexOf("/xml", 1) THEN
        LET m_reqInfo.outformat = "XML"
    ELSE
        LET m_reqInfo.outformat = "JSON"
    END IF

    TRY
        LET m_reqInfo.method = req.getMethod()
        CALL parseUrl(req.getUrl()) RETURNING m_reqInfo.path, m_reqInfo.query
    CATCH
        LET m_reqInfo.method = 'GET'

    END TRY
    LET str = base.StringTokenizer.create(m_reqInfo.query, "&")

    LET i = 1
    CALL m_reqInfo.items.clear()
    WHILE str.hasMoreTokens()
        LET token = str.nextToken()
        LET val = base.StringTokenizer.create(token, "=")
        IF val.hasMoreTokens() THEN
            LET m_reqInfo.items[i].name = val.nextToken()
        END IF
        IF val.hasMoreTokens() THEN
            LET m_reqInfo.items[i].value = val.nextToken()
        END IF
        LET i = i + 1
    END WHILE
END FUNCTION
FUNCTION getHeaderByName(areq, hname)
    DEFINE areq com.HTTPServiceRequest
    DEFINE hname STRING

    DEFINE aname STRING
    DEFINE iname STRING
    DEFINE i INT
    DEFINE n INT

    LET aname = hname.toLowerCase()
    TRY
        LET n = areq.getRequestHeaderCount()

        FOR i = 1 TO n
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

    LET i = url.getIndexOf("?", 1)
    IF i = 0 THEN
        RETURN url, NULL
    ELSE
        RETURN url.subString(1, i), url.subString(i + 1, url.getLength())
    END IF
END FUNCTION
FUNCTION setError(s)
    DEFINE s STRING
    DISPLAY s
END FUNCTION
