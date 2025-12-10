{===================== TIPOS =====================}

TYPE tIdDoc RECORD
  Version                        STRING,    -- "1.0"
  TipoeCF                        STRING,    -- "31","32",...
  eNCF                           STRING,
  FechaVencimientoSecuencia      STRING,    -- "dd-MM-AAAA"
  FechaEmision                   STRING,    -- "dd-MM-AAAA"
  FechaLimitePago                STRING,    -- opcional segun tipo
  NumeroFacturaInterna           STRING
END RECORD

TYPE tEmisor RECORD
  RNCEmisor                      STRING,
  RazonSocialEmisor              STRING,
  NombreComercial                STRING,
  DireccionEmisor                STRING,
  Municipio                      STRING,
  Provincia                      STRING
END RECORD

TYPE tComprador RECORD
  RNCComprador                   STRING,
  RazonSocialComprador           STRING,
  MunicipioComprador             STRING,
  ProvinciaComprador             STRING,
  IdentificadorExtranjero        STRING
END RECORD

TYPE tDetalle RECORD
  indicadorfacturacion           SMALLINT,   -- mapea a tasa/condición
  indicadorbienoservicio         SMALLINT,   -- 1 bien / 2 servicio (ej.)
  nombreitem                     STRING,
  unidadmedida                   STRING,
  cantidaditem                   DECIMAL(18,4),
  preciounitarioitem             DECIMAL(18,4),
  montoitem                      DECIMAL(18,2),
  numerolinea                    INTEGER
END RECORD

TYPE tTotales RECORD
  MontoGravadoTotal              DECIMAL(18,2),
  MontoGravadoI1                 DECIMAL(18,2),
  MontoGravadoI2                 DECIMAL(18,2),
  MontoGravadoI3                 DECIMAL(18,2),
  ITBIS1                         DECIMAL(18,2),
  ITBIS2                         DECIMAL(18,2),
  ITBIS3                         DECIMAL(18,2),
  TotalITBIS                     DECIMAL(18,2),
  TotalITBIS1                    DECIMAL(18,2),
  TotalITBIS2                    DECIMAL(18,2),
  TotalITBIS3                    DECIMAL(18,2),
  MontoExento                    DECIMAL(18,2),
  MontoTotal                     DECIMAL(18,2)
END RECORD

TYPE tECFDoc RECORD
  IdDoc        tIdDoc,
  Emisor       tEmisor,
  Comprador    tComprador,
  Detalles     DYNAMIC ARRAY OF tDetalle,
  Totales      tTotales
END RECORD

TYPE tError RECORD
  campo        STRING,
  code         STRING,
  message      STRING,
  severity     STRING    -- "error" | "warning"
END RECORD

TYPE tErrors DYNAMIC ARRAY OF tError

{=================== HELPERS GENÉRICOS ===================}

{ Agrega un error al arreglo y lo devuelve }
FUNCTION errs_add(errs tErrors, campo STRING, code STRING, msg STRING, sev STRING)
  CALL errs.appendElement()
  IF sev IS NULL OR sev="" THEN LET sev="error"  END IF
  LET errs[errs.getLength()].campo   = campo
  LET errs[errs.getLength()].code    = code
  LET errs[errs.getLength()].message = msg
  LET errs[errs.getLength()].severity= sev
  
END FUNCTION

FUNCTION require_field(errs tErrors, cond BOOLEAN, campo STRING, msg STRING)
  IF NOT cond THEN
     CALL errs_add(errs, campo, "required", msg, "error")
  END IF
END FUNCTION

FUNCTION append_errs(dst tErrors, src tErrors)
  DEFINE i INTEGER
  FOR i = 1 TO src.getLength()
    CALL dst.appendElement()
    LET dst[dst.getLength()] = src[i]
  END FOR
END FUNCTION


FUNCTION is_digits(s STRING) RETURNS BOOLEAN
  DEFINE i, ch INTEGER
  IF s IS NULL OR s.getLength() = 0 THEN RETURN FALSE END IF
  FOR i = 1 TO s.getLength()
    LET ch = ASCII(s.subString(i,i))
    IF ch < 48 OR ch > 57 THEN RETURN FALSE END IF  -- '0'..'9'
  END FOR
  RETURN TRUE
END FUNCTION

FUNCTION is_date_ddmmyyyy(s STRING) RETURNS BOOLEAN
  DEFINE d, m, y INTEGER
  DEFINE leap BOOLEAN
  DEFINE maxFeb INTEGER

  -- Largo y separadores
  IF s IS NULL OR s.getLength() <> 10 THEN RETURN FALSE END IF
  IF s.subString(3,3) <> "-" OR s.subString(6,6) <> "-" THEN RETURN FALSE END IF

  -- Partes numéricas
  IF NOT is_digits(s.subString(1,2)) THEN RETURN FALSE END IF
  IF NOT is_digits(s.subString(4,5)) THEN RETURN FALSE END IF
  IF NOT is_digits(s.subString(7,10)) THEN RETURN FALSE END IF

  -- A números
  LET d = s.subString(1,2)
  LET m = s.subString(4,5)
  LET y = s.subString(7,10)
  
  -- Rangos básicos
  IF NOT (d >= 1 AND d <= 31 AND m >= 1 AND m <= 12 AND y >= 1900) THEN
     RETURN FALSE
  END IF

  -- Meses y febrero con bisiesto
  CASE m
    WHEN 4 OR 6 OR 9 OR 11
      IF d > 30 THEN RETURN FALSE END IF
    WHEN 2
      LET leap = ((y MOD 4 = 0 AND y MOD 100 <> 0) OR (y MOD 400 = 0))
      IF leap THEN
         LET maxFeb = 29
      ELSE
         LET maxFeb = 28
      END IF
      IF d > maxFeb THEN RETURN FALSE END IF
  END CASE

  RETURN TRUE
END FUNCTION

FUNCTION is_amount_nonneg(v DECIMAL(18,4)) RETURNS BOOLEAN
  RETURN v IS NOT NULL AND v >= 0
END FUNCTION

FUNCTION is_tipo_ecf_valido(t STRING) RETURNS BOOLEAN
  CASE t
    WHEN "31" OR "32" OR "33" OR "34" OR "41" OR "43" OR "44" OR "45" OR "46" OR "47" RETURN TRUE
    OTHERWISE RETURN FALSE
  END CASE
END FUNCTION

{ Parametrizable en SQL: umbral consumo para exigir RNC comprador }
FUNCTION get_param_decimal(clave STRING, def DECIMAL(18,2)) RETURNS DECIMAL(18,2)
  DEFINE v DECIMAL(18,2)
  LET v = def
  WHENEVER ERROR CONTINUE
  PREPARE st FROM "SELECT TRY_CONVERT(NUMERIC(18,2), valor) FROM dbo.ecf_parametros WHERE clave = ?"
  EXECUTE st USING clave INTO v

  IF v IS NULL THEN 
     RETURN def 
  ELSE 
     RETURN v 
  END IF
END FUNCTION

{ Catálogos en SQL: ejemplo unidad medida }
FUNCTION cat_unidad_valida(cod STRING) RETURNS BOOLEAN
  DEFINE c INT
  LET c = 0
  WHENEVER ERROR CONTINUE
  PREPARE st FROM "SELECT 1 FROM dbo.ecf_unidades_medida WHERE codigo = ?"
  EXECUTE st USING cod INTO c
  RETURN (c = 1)
END FUNCTION
