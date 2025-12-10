IMPORT util

-- Emite un token nuevo para un client_id (lo devuelves al integrador)
FUNCTION issue_token(client_id STRING, ttl_minutes INTEGER, scope STRING)
  DEFINE tok,rnc,err_code,err_msg,exp,exp1 STRING,
         usuario,clave VARCHAR(50),
         ok BOOLEAN
  
  

  LET usuario = 'conectarse'
  LET clave = 'XLmmjvsd2020'
  
  CONNECT TO "api"  USER usuario USING clave
  
  PREPARE st FROM " EXEC dbo.usp_IssueApiToken @rnc=?, @ttl_minutes=?, @scope=?";
  EXECUTE st USING client_id, ttl_minutes, scope INTO tok, exp, scope

  DISCONNECT CURRENT
  IF tok IS NOT NULL THEN
     CALL validate_token(tok) RETURNING ok,rnc,exp1,scope
   
  END IF
  
  RETURN tok,exp
END FUNCTION


-- ok, rnc, scope, exp
FUNCTION validate_token(token STRING) 
  RETURNS (BOOLEAN, STRING, STRING, DATETIME YEAR TO SECOND)

  DEFINE ok    BOOLEAN
  DEFINE rnc   STRING
  DEFINE scope STRING
  DEFINE exp   DATETIME YEAR TO SECOND
  DEFINE revoked SMALLINT
  DEFINE is_active SMALLINT,
         usuario,clave VARCHAR(50) 

  LET ok = FALSE
  
  LET usuario = 'conectarse'
  LET clave = 'XLmmjvsd2020'
  LET ok = FALSE
  
  CONNECT TO "api"  USER usuario USING clave
  
  PREPARE st FROM "EXEC dbo.usp_ValidateApiToken @token=?";
  -- Asegúrate que el SP devuelva: rnc, expires_at_utc, scope, revoked, is_active
  EXECUTE st USING token INTO rnc, exp, scope, revoked, is_active

  IF STATUS <> NOTFOUND THEN
     LET ok = TRUE
  END IF
   # DISPLAY "DATA: ",sqlca.sqlcode," IS AC:",is_active," exp ",exp," ok ",ok
  { AQUI SE ESTABA VALIDANDO EL TOKEN CON LA FECHA DE EXPIRACION, SE MODIFICO EL SP PARA QUE SOLO PRESENTARA LO QUE ENCUENTRE,
    SI VIENEO NOTFOUND, ENTONCES ESTA EXPIRADO O NO TIENE TOKEN

  IF sqlca.sqlcode = 0   THEN
     LET ok = TRUE
  END IF

    }
  DISCONNECT CURRENT 
  RETURN ok, rnc, scope, exp
END FUNCTION
