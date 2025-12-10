IMPORT util
IMPORT xml
IMPORT os

TYPE T_Field RECORD
    field_id INTEGER,
    section STRING,
    name STRING,
    xpath STRING,
    dtype STRING,
    decimals INTEGER,
    enum_table STRING,
    repeatable INTEGER,
    description STRING
END RECORD

TYPE T_FieldList DYNAMIC ARRAY OF T_Field

DEFINE st STRING



FUNCTION valida(rnc_path,xml_text)

  DEFINE ok INT, tipo CHAR(2), rnc_xml VARCHAR(50), jerr VARCHAR(4000)
  DEFINE usuario,clave VARCHAR(50),
      rnc_path,xml_text STRING


  LET usuario = 'conectarse'
  LET clave = 'XLmmjvsd2020'
  
  CONNECT TO "api" USER usuario USING clave
{
    PREPARE st FROM
   "DECLARE @ok int, @tipo char(2), @rnc varchar(50), @errs nvarchar(4000)
    EXEC dbo.usp_ValidateECFXml
      @rnc_path      = ?,
      @xml_text      = ?,
      @ok            = @ok   OUTPUT,
      @tipo_ecf_out  = @tipo OUTPUT,
      @rnc_emisor_out= @rnc  OUTPUT,
      @json_errors   = @errs OUTPUT
  "
}
#WHENEVER ERROR CONTINUE
   PREPARE st FROM "{ call dbo.usp_ValidateECFXml(?, ?, ?, ?, ?, ?) }"
    EXECUTE st USING
      rnc_path IN,
      xml_text IN,
      ok       OUT,
      tipo     OUT,
      rnc_xml  OUT,
      jerr     OUT
#SELECT CAST(@ok as INT), @tipo, @rnc, CAST(@errs as VARCHAR(4000))
    DISCONNECT CURRENT
    
    
    IF ok = 1 THEN
         RETURN 200, '{"status":"valid"}'
      ELSE
         -- 'jerr' YA es JSON; no lo serialices de nuevo
         RETURN 422, jerr
      END IF
END FUNCTION
