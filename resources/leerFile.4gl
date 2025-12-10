IMPORT os

FUNCTION read_text_file(p STRING) RETURNS STRING
  DEFINE ch  base.Channel
  DEFINE buf STRING
  DEFINE out STRING

  IF p IS NULL OR p = "" THEN
     RETURN NULL
  END IF

  IF NOT os.Path.exists(p) THEN
     RETURN NULL
  END IF

  LET ch = base.Channel.create()
  TRY
    CALL ch.openFile(p, "r")           -- no retorna status
  CATCH
    RETURN NULL                        -- no se pudo abrir
  END TRY

  WHILE ch.isEof() = 0                 -- EOF controlado por isEof()
    LET buf = ch.readLine()            -- SIN parámetros, devuelve STRING
    IF buf IS NOT NULL THEN
       IF out IS NULL THEN
          LET out = buf
       ELSE
          LET out = out || "\n" || buf
       END IF
    END IF
  END WHILE

  CALL ch.close()
  RETURN out
END FUNCTION
