IMPORT com
IMPORT util


FUNCTION docs_json(rnc STRING) RETURNS STRING
  DEFINE s STRING
  LET s = '{'
  LET s = s , '"service":"NACE e-CF API","version":"1.0",'
  LET s = s , '"rnc":"' , rnc , '",'
  LET s = s , '"endpoints":{"submit":"POST /gas/ws/r/{rnc}/fe/v1/ecf","schema":"GET /gas/ws/r/{rnc}/fe/v1/schema/ecf?type=E31","statusById":"GET /gas/ws/r/{rnc}/fe/v1/ecf/{numeroFacturaInterna}","pull":"GET /gas/ws/r/{rnc}/fe/v1/ecf?updated_since=YYYY-MM-DDTHH:mm:ssZ&page_size=200"},'
  LET s = s , '"requirements":{"auth":"Authorization: Bearer <token>","contentTypes":["application/xml","multipart/form-data"],"maxSizeMB":5,"idempotencyHeader":"X-Idempotency-Key"},'
  LET s = s , '"xml":{"root":"eCF","versionAttr":"1.0","sections":["IdDoc","Emisor","Comprador","Detalles","Totales"],"sampleUrl":"/gas/ws/r/{rnc}/fe/v1/schema/ecf?format=sample&type=E31"}}'
  RETURN s
END FUNCTION

FUNCTION handle_info(req1 com.HttpServiceRequest)
  DEFINE token,auth STRING, ok BOOLEAN, rnc STRING, scope STRING
  DEFINE exp DATETIME YEAR TO SECOND
  LET token = getHeaderByName(req1, "Authorization")
  DISPLAY "TOKEN ",token
  #DISPLAY "token8 ",req1.getRequestHeaderName(8)
  DISPLAY "token9 ",req1.getRequestHeaderName(9)
  {DISPLAY "token7 ",req1.getRequestHeaderName(7)
  DISPLAY "token6 ",req1.getRequestHeaderName(6)
  DISPLAY "token5 ",req1.getRequestHeaderName(5)
  DISPLAY "token4 ",req1.getRequestHeaderName(4)
  DISPLAY "token3 ",req1.getRequestHeaderName(3)
  DISPLAY "token2 ",req1.getRequestHeaderName(2)
  DISPLAY "token1 ",req1.getRequestHeaderName(1)
  
} 
  
  IF token IS NULL OR token NOT LIKE "Bearer %" THEN
     RETURN 401, '{"error":{"code":"401","message":"Falta Authorization: Bearer"}}'
  END IF
  #LET token = token.trim()
  LET auth = token
  CALL extract_bearer(auth) RETURNING token
  
  CALL validate_token(token) RETURNING ok, rnc, scope, exp
  IF NOT ok THEN
     RETURN 403, '{"error":{"code":"403","message":"Token invalido o expirado"}}'
  END IF
  DISPLAY "en hadle info: ",rnc
  RETURN 200, docs_json(rnc)
END FUNCTION

FUNCTION handle_schema(req1 com.HttpServiceRequest, url STRING) RETURNS (INTEGER, STRING)
  DEFINE q STRING
  LET q = '<eCF version="1.0"><IdDoc>...</IdDoc><Emisor>...</Emisor><Comprador>...</Comprador><Detalles><Detalle>...</Detalle></Detalles><Totales>...</Totales></eCF>'
  -- Si quieres XSD, aquí puedes cargar de disco y devolverlo con text/xml
  RETURN 200, q
END FUNCTION

FUNCTION handle_post_ecf(req1 com.HttpServiceRequest, url STRING) RETURNS (INTEGER, STRING)
  DEFINE token VARCHAR(300), ok BOOLEAN, rnc STRING, scope STRING
  DEFINE exp DATETIME YEAR TO SECOND
  DEFINE rcode INT, resp STRING, ohash STRING

  LET token = getHeaderByName(req1, "Authorization")
  IF token IS NULL OR token NOT LIKE "Bearer %" THEN
     RETURN 401, '{"error":{"code":"missing_auth","message":"Falta Authorization: Bearer"}}'
  END IF
  LET token = token[8,255]
  CALL validate_token(token) RETURNING ok, rnc, scope, exp
  IF NOT ok THEN
     RETURN 403, '{"error":{"code":"invalid_token","message":"Token inválido o expirado"}}'
  END IF

  RETURN 200,'{"OK":{"code":"OK","message":"Correcto Token "}}'
{  -- Reutiliza tu pipeline actual:
  CALL xmldata(req1, url) RETURNING rcode, resp, ohash
  IF rcode = 200 THEN
     -- resp ya debe contener tu JSON; si no, construye uno aquí
     RETURN 200, resp
  ELSE
     RETURN rcode, resp
  END IF}
END FUNCTION
FUNCTION send_json_ok(req1,payload )
  DEFINE req1 com.HttpServiceRequest,
         payload STRING 
  CALL send_json(req1,200, payload)
END FUNCTION

FUNCTION send_json_error(req1, status ,code , message )
  DEFINE body STRING,status INTEGER,code STRING, message STRING
  DEFINE req1 com.HttpServiceRequest
  LET body = '{ "error": { "code":"',code,'", "message":"',message,'" } }'
  DISPLAY "DIO ERROR: ",body
  LET status = code
  CALL send_json(req1,status, body)
END FUNCTION


FUNCTION want_html() RETURNS BOOLEAN
  DEFINE req1 com.HttpServiceRequest
  DEFINE accept STRING
  DEFINE url STRING, pos INTEGER, qs STRING

  LET req1 = com.WebServiceEngine.GetHTTPServiceRequest(-1)

  -- 1) Por header Accept
  LET accept = req1.getRequestHeaderValue("Accept")
  IF accept IS NOT NULL AND accept.getIndexOf("text/html",1) > 0 THEN
     RETURN TRUE
  END IF

  -- 2) (Opcional) por query ?format=html, usando getUrl() si incluye el query
  LET url = req1.getUrl()                     -- p.ej. https://host/.../info?format=html
  LET pos = url.getIndexOf("?",1)
  IF pos > 0 THEN
     LET qs = url.subString(pos+1, url.getLength())
     IF qs.getIndexOf("format=html",1) > 0 THEN
        RETURN TRUE
     END IF
  END IF

  RETURN FALSE
END FUNCTION

FUNCTION send_json(req1,status, body )
  DEFINE req1 com.HttpServiceRequest,
         status INTEGER,body STRING
     
  CALL req1.setResponseHeader("Access-Control-Allow-Origin", "*")
  CALL req1.SetResponseHeader("Content-Type","application/json; charset=utf-8")
  CALL req1.SetResponseHeader("Cache-Control","no-store")
  IF status = 200 THEN
  CALL req1.sendTextResponse(200, "OK", body)
  ELSE
  CALL req1.sendTextResponse(status, body,body)
  END IF
END FUNCTION

FUNCTION send_html(req1 com.HttpServiceRequest,body STRING)
  
  #LET req = com.WebServiceEngine.GetHTTPServiceRequest(-1)
  CALL req1.SetResponseHeader("Content-Type","text/html; charset=utf-8")
  
  CALL req1.sendTextResponse(200, "OK", body)
END FUNCTION

FUNCTION send_err(req1,status , code , msg )
  DEFINE b STRING,status INTEGER, code STRING, msg STRING
  DEFINE req1 com.HttpServiceRequest
  LET b = '{ "error": { "code":"',code,'", "message":"',msg,'" } }'
  CALL send_json(req1,status, b)
END FUNCTION

FUNCTION docs_public_html() 
  DEFINE h STRING
  LET h = ""
  LET h = h,'<!doctype html><html><head><meta charset="utf-8">'
  LET h = h,'<title>NACE e-CF API</title>'
  LET h = h,'<style>body{font:14px/1.4 system-ui,Segoe UI,Arial;padding:24px;}'
  LET h = h,'code,pre{background:#f6f8fa;padding:8px;border-radius:6px;display:block;overflow:auto}'
  LET h = h,'h1{margin:0 0 8px} .small{color:#666}</style></head><body>'
  LET h = h,'<h1>NACE e-CF API</h1><div class="small">v1</div>'
  LET h = h,'<h2>Autenticaci&oacute;n</h2><p>Solicita tu acceso a soporte de <b>NACE SERVICIOS MULTIPLES, SRL</b>. '
  LET h = h,'Telefonos: (809)847-3878  / (809)579-8379</p>'
  LET h = h,'<h2>Endpoints</h2><ul>'
  LET h = h,'<li><code>POST /gas/ws/r/{rnc}/fe/v1/token</code> — Obtener Token Autorizacion</li><pre>Authorization: Bearer &lt;TOKEN&gt;</pre>'
  LET h = h,'<li><code>POST /gas/ws/r/{rnc}/fe/v1/ecf</code> — Enviar XML e-CF</li>'
  LET h = h,'<li><code>GET  /gas/ws/r/{rnc}/fe/v1/ecf/{NumeroFacturaInterna}</code> — Estado</li>'
  LET h = h,'<li><code>GET  /gas/ws/r/{rnc}/fe/v1/schema/ecf?format=sample&amp;type=E31</code> — XML ejemplo</li>'
  LET h = h,'</ul>'
  LET h = h,'<h2>Ejemplo curl</h2>'
  LET h = h,'<pre>curl -X POST "https://nace.access.ly/gas/ws/r/{rnc}/fe/v1/ecf" \&#10;'
  LET h = h,'-H "Authorization: Bearer &lt;TOKEN&gt;" \&#10;'
  LET h = h,'-H "Content-Type: application/xml" \&#10;'
  LET h = h,'--data-binary @factura.xml</pre>'
  LET h = h,'<h2>XML m&iacute;nimo</h2><pre>&lt;eCF version="1.0"&gt;&#10;  &lt;IdDoc&gt;&#10;    &lt;TipoeCF&gt;E31&lt;/TipoeCF&gt;&#10;'
  LET h = h,'    &lt;eNCF&gt;E3100000000001&lt;/eNCF&gt;&#10;    &lt;FechaEmision&gt;2025-08-20&lt;/FechaEmision&gt;&#10;'
  LET h = h,'    &lt;FechaLimitePago&gt;2025-09-20&lt;/FechaLimitePago&gt;&#10;'
  LET h = h,'    &lt;NumeroFacturaInterna&gt;F-000123&lt;/NumeroFacturaInterna&gt;&#10;  &lt;/IdDoc&gt;&#10;'
  LET h = h,'  &lt;Emisor&gt;...&lt;/Emisor&gt;&#10;  &lt;Comprador&gt;...&lt;/Comprador&gt;&#10;'
  LET h = h,'  &lt;Detalles&gt;&lt;Detalle&gt;...&lt;/Detalle&gt;&lt;/Detalles&gt;&#10;  &lt;Totales&gt;...&lt;/Totales&gt;&#10;'
  LET h = h,'&lt;/eCF&gt;</pre>'
  LET h = h,'<p class="small"><b>Ayuda? 829-847-3878</b></p>'
  LET h = h,'</body></html>'
  
  RETURN h
END FUNCTION
FUNCTION handle_public_info(req1 com.HttpServiceRequest )
  
  CALL send_html(req1,docs_public_html())
END FUNCTION
{ Une paths sin “//” }
FUNCTION join_path(dir STRING, name STRING) RETURNS STRING
  DEFINE dlen INTEGER
  IF dir IS NULL OR dir = "" THEN
     RETURN name
  END IF
  LET dlen = dir.getLength()
  IF dir.subString(dlen,dlen) = "/" THEN
     RETURN dir || name
  ELSE
     RETURN dir || "/" || name
  END IF
END FUNCTION

{ Asegura extensión .xml (si ya la tiene .xml / .XML no hace nada) }
FUNCTION ensure_xml_ext(p STRING) RETURNS STRING
  DEFINE len INTEGER, last4 STRING
  IF p IS NULL OR p = "" THEN RETURN p END IF
  LET len = p.getLength()
  IF len >= 4 THEN
     LET last4 = p.subString(len-3,len)
     IF last4 = ".xml" OR last4 = ".XML" THEN
        RETURN p
     END IF
  END IF
  IF p.subString(len,len) = "." THEN
     RETURN p || "xml"  -- si terminaba en punto
  END IF
  RETURN p || ".xml"
END FUNCTION

FUNCTION extract_bearer(auth STRING) RETURNS STRING
  DEFINE s STRING
  IF auth IS NULL THEN RETURN NULL END IF

  LET s = auth.trimWhiteSpace()

  -- case-insensitive: "Bearer " / "bearer " / "BEARER "
  IF s.getIndexOf("Bearer ",1) = 1 OR
     s.getIndexOf("bearer ",1) = 1 OR
     s.getIndexOf("BEARER ",1) = 1 THEN
     LET s = s.subString(8, s.getLength())  -- quita "Bearer "
  END IF

  RETURN s.trimWhiteSpace()
END FUNCTION
FUNCTION rfce_umbral() RETURNS DECIMAL(16,2)
  DEFINE s STRING
  LET s = fgl_getenv("RFCE_THRESHOLD")
  IF s IS NULL OR s = "" THEN
     RETURN 250000.00  -- default doc oficial; cambia env si necesitas 25000.00
  END IF
  RETURN s
END FUNCTION
FUNCTION rfce_aplica(tipoecf SMALLINT, montoTotal DECIMAL(16,2))
  IF (tipoecf = 32 AND montoTotal < rfce_umbral()) THEN
     RETURN FALSE
  ELSE
     RETURN TRUE  
  END IF
  
END FUNCTION
FUNCTION to2(d DECIMAL(16,2)) RETURNS STRING
  DEFINE f STRING
  LET f = "################.##"
  IF d IS NULL THEN
     RETURN "0.00"
  END IF
  RETURN d USING f
END FUNCTION
FUNCTION xml_escape(p STRING) RETURNS STRING
  DEFINE sb base.StringBuffer
  DEFINE i INTEGER
  DEFINE c STRING
  IF p IS NULL THEN
     RETURN ""
  END IF
  LET sb = base.StringBuffer.create()
  FOR i = 1 TO LENGTH(p)
    LET c = p.subString(i,1)                      -- un carácter
    CASE
      WHEN c = "&"   CALL sb.append("&amp;")
      WHEN c = "<"   CALL sb.append("&lt;")
      WHEN c = ">"   CALL sb.append("&gt;")
      WHEN c = '"'   CALL sb.append("&quot;")
      WHEN c = "'"   CALL sb.append("&apos;")
      OTHERWISE         CALL sb.append(c)
    END CASE
  END FOR
  RETURN sb.toString()
END FUNCTION

FUNCTION rfce_build_xml(
  tpoencf SMALLINT,
  encf STRING, tipoIngresos SMALLINT, tipoPago SMALLINT,
  rncEmisor STRING,IndentificadorEx STRING, razonEmisor STRING,
  fechaEmision STRING,
  rncComprador STRING, razonComprador STRING,
  -- Totales:
  montoGravadoTotal DECIMAL(16,2),
  montoGravadoI1    DECIMAL(16,2),
  montoGravadoI3    DECIMAL(16,2),
  montoExento       DECIMAL(16,2),
  totalITBIS        DECIMAL(16,2),
  totalITBIS1       DECIMAL(16,2),
  totalITBIS3       DECIMAL(16,2),
  montoTotal        DECIMAL(16,2),
  codigoSeguridad   STRING,
  formaPago STRING,montoPago DEC(16,2)
  -- opcionales del comprador (pueden venir vacíos)
  
) 
  DEFINE sb base.StringBuffer
  DEFINE f2 STRING

  LET sb = base.StringBuffer.create()
  LET f2 = "################.##"

  
  CALL sb.append('<?xml version="1.0" encoding="UTF-8"?>')
  CALL sb.append('\n<RFCE xmlns:xs="http://www.w3.org/2001/XMLSchema">')
  CALL sb.append('\n  <Encabezado xmlns:xs="http://www.w3.org/2001/XMLSchema">')
  CALL sb.append('\n    <Version>1.0</Version>')

  -- IdDoc (orden correcto)
  CALL sb.append('\n    <IdDoc>')
  CALL sb.append('\n      <TipoeCF>');       CALL sb.append(tpoencf USING "&&");         CALL sb.append( '</TipoeCF>')
  CALL sb.append('\n      <eNCF>');           CALL sb.append(encf);           CALL sb.append('</eNCF>')
  CALL sb.append('\n      <TipoIngresos>');   CALL sb.append(tipoIngresos USING"&&");   CALL sb.append('</TipoIngresos>')
  CALL sb.append('\n      <TipoPago>');       CALL sb.append(tipoPago);                  CALL sb.append('</TipoPago>')
  CALL sb.append('\n      <TablaFormasPago>');
  CALL sb.append('\n         <FormaDePago>');
  CALL sb.append('\n            <FormaPago>');   CALL sb.append(formaPago); CALL sb.append('</FormaPago>');
  CALL sb.append('\n              <MontoPago>'); CALL sb.append(montoPago);  CALL sb.append('</MontoPago>');
  CALL sb.append('\n            </FormaDePago>');
  CALL sb.append('\n          </TablaFormasPago>');

  CALL sb.append('\n    </IdDoc>')

  -- Emisor
  CALL sb.append('\n    <Emisor>')
  CALL sb.append('\n      <RNCEmisor>');       CALL sb.append(rncEmisor);      CALL sb.append('</RNCEmisor>')
  CALL sb.append('\n      <RazonSocialEmisor>');CALL sb.append(razonEmisor);    CALL sb.append('</RazonSocialEmisor>')
  CALL sb.append('\n      <FechaEmision>');    CALL sb.append(fechaEmision);   CALL sb.append('</FechaEmision>')
  CALL sb.append('\n    </Emisor>')

     CALL sb.append('\n    <Comprador>')
     IF IndentificadorEx IS NULL THEN
     CALL sb.append('\n      <RNCComprador>');        CALL sb.append(rncComprador);   CALL sb.append('</RNCComprador>')
     ELSE
     CALL sb.append('\n      <IdentificadorExtranjero>');        CALL sb.append(IndentificadorEx);   CALL sb.append('</IdentificadorExtranjero>')
     END IF
     CALL sb.append('\n      <RazonSocialComprador>'); CALL sb.append(razonComprador); CALL sb.append('</RazonSocialComprador>')
     CALL sb.append('\n    </Comprador>')

  -- Totales
  CALL sb.append('\n    <Totales>')
  IF totalITBIS >0 THEN
     CALL sb.append('\n      <MontoGravadoTotal>'); CALL sb.append(montoGravadoTotal USING "<<<<<<<<<<<<&&.##"); CALL sb.append('</MontoGravadoTotal>')
     CALL sb.append('\n      <MontoGravadoI1>');    CALL sb.append(montoGravadoI1    USING "<<<<<<<<<<<<&&.##"); CALL sb.append('</MontoGravadoI1>')
     CALL sb.append('\n      <MontoGravadoI3>');    CALL sb.append(montoGravadoI3    USING "<<<<<<<<<<<<&&.##"); CALL sb.append('</MontoGravadoI3>')
  END IF
  IF montoExento > 0 THEN
     CALL sb.append('\n      <MontoExento>');       CALL sb.append(montoExento       USING "<<<<<<<<<<<<&&.##"); CALL sb.append('</MontoExento>')
  END IF

  IF totalITBIS > 0 THEN
     CALL sb.append('\n      <TotalITBIS>');        CALL sb.append(totalITBIS        USING "<<<<<<<<<<<<&&.##"); CALL sb.append('</TotalITBIS>')
     CALL sb.append('\n      <TotalITBIS1>');       CALL sb.append(totalITBIS1       USING "<<<<<<<<<<<<&&.##"); CALL sb.append('</TotalITBIS1>')
  END IF

  --  CALL sb.append('\n      <TotalITBIS3>');       CALL sb.append(totalITBIS3       USING "<<<<<<<<<<<<&&.##"); CALL sb.append('</TotalITBIS3>')
  CALL sb.append('\n      <MontoTotal>');        CALL sb.append(montoTotal        USING "<<<<<<<<<<<<&&.##"); CALL sb.append('</MontoTotal>')
  CALL sb.append('\n    </Totales>')
  CALL sb.append('\n      <CodigoSeguridadeCF>');CALL sb.append(codigoSeguridad); CALL sb.append('</CodigoSeguridadeCF>')
--  CALL sb.append('\n      <CodigoSeguridadeCF>MM12l=</CodigoSeguridadeCF>')
  CALL sb.append('\n  </Encabezado>')
  CALL sb.append('\n</RFCE>')

  RETURN sb.toString()
END FUNCTION
FUNCTION buscaoperacion(ncf)
  DEFINE ncf,tipooperacion STRING

  IF ncf.trim() ='32' THEN
     
     LET tipooperacion = 'consumo'
  ELSE
     LET tipooperacion = 'normal'  
  END IF
  RETURN tipooperacion
END FUNCTION
