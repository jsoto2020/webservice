IMPORT com
IMPORT XML
IMPORT os
IMPORT util
IMPORT security

DEFINE ambiente STRING
FUNCTION recepcion(req, url)
    DEFINE
        req com.HttpServiceRequest,
        resp com.HttpResponse,
        url,
                mensaje,
                rnc_comp,
                rnc_e,
                rnc_c,
                rnc_ex,
                e_ncf,
                tipoecf,
                filexml,
                filefirmado,
                cmd,
                tmpfile,
                ruta_tmp,
                ruta_original,
                mensaje4,
                xml_contenido,
                tiporecepcion,
                xoperacion,
                krespuesta,
                formaPago,
                ruta_fileFirmados_FC,
                nombreFile,
                xml_contenido_guardar,
                DireccionComprador,
                DireccionEmisor
            STRING,
        doc om.DomDocument,
        docu xml.DomDocument,
        out om.XmlReader,
        r om.XmlReader,
        a om.SaxAttributes,
        rcode, xsucid, xbodega INT,
        kok, es_rfce BOOLEAN,
        xhash VARCHAR(10)

    DEFINE detalleFactura DYNAMIC ARRAY OF RECORD
        IndicadorFacturacion VARCHAR(1),
        nombreitem VARCHAR(100),
        IndicadorBienoServicio VARCHAR(1),
        cantidadItem DEC(15, 2),
        precio DEC(16, 2),
        monto DEC(16, 2)
    END RECORD

    DEFINE jrespuesta RECORD
        trackid,
                codigo,
                estado,
                rnc,
                encf,
                secuenciaUtilizada,
                fechaRecepcion,
                mensaje
            STRING,
        detalles DYNAMIC ARRAY OF RECORD
            valor, mensajes STRING
        END RECORD
    END RECORD

    DEFINE
        mensaje2 RECORD
            dgii, api, url, fileFirmdo STRING

        END RECORD,
        data1,
                s,
                rs,
                chFechaFirma,
                xfechaEmision,
                fechaVencimientoSecuencia,
                qrurl,
                rutaFC
            STRING,
        montoTotal, montoPago DEC(16, 2),
        fechaFirma DATETIME YEAR TO MINUTE

    DEFINE
        razonComprador, razonEmisor STRING,
        montoGravadoTotal,
                montoGravadoI1,
                montoGravadoI3,
                totalITBIS,
                totalITBIS1,
                totalITBIS3,
                montoExento
            DEC(16, 2),
        codigoSeguridad VARCHAR(10),
        tipoIngresos, tipoPago SMALLINT
        
    CALL STARTLOG("recibir.txt")

    LET ruta_tmp = FGL_GETENV("RUTA_XML_TMP")
    LET ruta_original = FGL_GETENV("RUTA_XML_ORIGINALES")
    LET rnc_comp = FGL_GETENV("DATA_RNC")
    LET rutaFc = FGL_GETENV("RUTA_XML_ORIGINALES_FC")
    LET ruta_fileFirmados_FC = FGL_GETENV("RUTA_XML_FIRMADOS_FC")

    LET docu = xml.DomDocument.Create()
    CALL docu.setFeature("whitespace-in-element-content", FALSE)
    LET cmd = req.readFileRequest()

    CALL docu.load(cmd)

    DISPLAY "CMD: ", cmd
    LET tmpfile =
        ruta_tmp CLIPPED,
        "/",
        os.Path.baseName(cmd),
        ".xml" #,os.Path.extension(cmd)
    DISPLAY "RUTA TMP: ", tmpfile
    CALL docu.save(tmpfile)
    CALL getxmldata(
        tmpfile)
        RETURNING rnc_e,
            rnc_c,
            rnc_ex,
            e_ncf,
            tipoecf,
            xfechaEmision,
            montoTotal,
            razonEmisor,
            TipoIngresos,
            TipoPago,
            montoGravadoTotal,
            montoGravadoI1,
            montoGravadoI3,
            totalITBIS,
            totalITBIS1,
            totalITBIS3,
            razonComprador,
            codigoSeguridad,
            formaPago,
            montoPago,
            fechaVencimientoSecuencia,
            DireccionComprador,
            DireccionEmisor,
            detalleFactura

    IF rnc_comp IS NULL OR LENGTH(rnc_comp) = 0 THEN
        RETURN 500, '{"error":{"code":"invalid_configuration","message":"DATA_RNC no esta configurado"}}'
    END IF
    IF rnc_e IS NULL OR LENGTH(rnc_e) = 0 THEN
        RETURN 400, '{"error":{"code":"invalid_xml","message":"Falta RNCEmisor"}}'
    END IF
    IF rnc_c IS NOT NULL AND rnc_c = rnc_comp THEN
        # Restaurar en TMP los bytes originales, sin serializar ni alterar la firma.
        LET kok = os.Path.copy(cmd, tmpfile)
        IF NOT kok THEN
            RETURN 500, '{"error":{"code":"storage_error","message":"No se pudo preparar el XML original en TMP"}}'
        END IF
        CALL guardar_ecf_proveedor(tmpfile, rnc_comp, rnc_e, e_ncf)
            RETURNING rcode, data1
        RETURN rcode, data1
    END IF
    IF rnc_e <> rnc_comp THEN
        LET mensaje4 =
            '{ "error": { "code":"invalid_client", "message":"Cliente inv?lido, no se puede firmar xml" } }'
        LET data1 = util.JSON.stringify(mensaje4)
        RETURN 401, data1
    END IF
    CALL docu.load(tmpfile)
    LET xml_contenido = docu.saveToString()

    #    CALL valida(rnc_e,xml_contenido) RETURNING rcode,mensaje4
    #    IF rcode <> 200 THEN
    #       LET mensaje4 = '{ "error": { "code":"validation_failed", "message":',mensaje4 CLIPPED,' } }'
    #       RETURN rcode,mensaje4
    #    END IF

    # DGII: RFCE solo para E32 con MontoTotal inferior a RD$250,000.00.
    # Desde RD$250,000.00 inclusive se remite el e-CF completo por Recepcion.
    IF tipoecf = "32" AND montoTotal IS NULL THEN
        RETURN 400, '{"error":{"code":"invalid_xml","message":"Falta MontoTotal para determinar la recepcion del E32"}}'
    END IF
    LET es_rfce = FALSE
    IF tipoecf = "32" AND montoTotal < 250000.00 THEN
        LET es_rfce = TRUE
    END IF

    LET xoperacion = 'adicionar'
    IF NOT es_rfce THEN
        LET filexml =
            ruta_original CLIPPED,
            "/",
            rnc_e CLIPPED,
            e_ncf CLIPPED,
            ".xml" #,os.Path.extension(cmd)
        LET tiporecepcion = 'normal'
        IF tipoecf = "32" AND montoTotal >= 250000.00 THEN
            LET tiporecepcion = 'consumo'
        END IF
    END IF
    IF es_rfce THEN
        LET filexml =
            rutafc CLIPPED,
            rnc_e CLIPPED,
            e_ncf CLIPPED,
            ".xml" #,os.Path.extension(cmd)

        LET tiporecepcion = 'normal32'
    END IF
    # ADICIONAR LA FECHA Y LA HORA A FIRMAR

    CALL add_fecha_hora_firma_str(
        xml_contenido, filexml)
        RETURNING rs, chFechaFirma
    DISPLAY "se inserto la fecha firma: ", rs
    CALL docu.loadFromString(rs)

    CALL docu.save(filexml)

    LET ambiente = NULL
    CALL buscaAmbiente(rnc_e) RETURNING ambiente

    IF ambiente IS NULL THEN
        LET mensaje4 =
            '{ "error": { "code":"invalid_ambiente", "message":"Los ambientes de la DGII, TEST, PRODUCCION,CERTIFICACION" } }'
        RETURN 423, mensaje4
    END IF
    # Recepcion normal: incluye E32 con MontoTotal >= RD$250,000.00.
    IF NOT es_rfce THEN

        TRY

            LET krespuesta = 'NO TIENE RESPUESTA'

            CALL procesoEncf(
                filexml,
                ambiente,
                tiporecepcion,
                xsucid,
                xbodega,
                xoperacion,
                krespuesta,
                tipoecf)
                RETURNING xhash, krespuesta, rcode, fileFirmado

            -- 1) No doble-codifiques: usa el JSON nativo que devuelve DGII
            LET data1 = krespuesta

            -- 2) Persiste para auditor?a con ese mismo JSON
            CALL util.JSON.parse(krespuesta, jrespuesta)
            #   CALL persist_xml_from_file(xml_contenido, jrespuesta.trackid, xhash, data1, jrespuesta.estado)
            -- 3) Relee datos y arma el QR
            DISPLAY "ANTES DE LLAMADA GETXML: ",filefirmado
            CALL getxmldata(
                fileFirmado)
                RETURNING rnc_e,
                    rnc_c,
                    rnc_ex,
                    e_ncf,
                    tipoecf,
                    xfechaEmision,
                    montoTotal,
                    razonEmisor,
                    TipoIngresos,
                    TipoPago,
                    montoGravadoTotal,
                    montoGravadoI1,
                    montoGravadoI3,
                    totalITBIS,
                    totalITBIS1,
                    totalITBIS3,
                    razonComprador,
                    codigoSeguridad,
                    formaPago,
                    montoPago,
                    fechaVencimientoSecuencia,
                    DireccionComprador,
                    DireccionEmisor,
                    detalleFactura

            IF LENGTH(rnc_c) > 0 THEN
                LET rnc_comp = rnc_c
            END IF
            IF LENGTH(rnc_ex) > 0 THEN
                LET rnc_comp = rnc_ex
            END IF

            CALL qrcode(
                rnc_comp,
                rnc_e,
                e_ncf,
                xfechaEmision,
                montoTotal,
                chFechaFirma,
                xhash,
                tipoecf)
                RETURNING qrurl

            CALL insert_factura_from_xml(
                tipoecf,
                e_ncf,
                tipoIngresos,
                tipoPago,
                rnc_e,
                razonEmisor,
                xfechaEmision,
                rnc_comp,
                razonComprador,
                montoGravadoTotal,
                montoGravadoI1,
                montoGravadoI3,
                montoExento,
                totalITBIS,
                totalITBIS1,
                totalITBIS3,
                montoTotal,
                formaPago,
                montoPago,
                fechaVencimientoSecuencia,
                jrespuesta.trackid,
                xhash,
                krespuesta,
                jrespuesta.estado,
                qrurl,
                DireccionComprador,
                chFechaFirma,
                DireccionEmisor,
                detalleFactura)

            -- 4) Anexa hash, fechaFirmaDigital y qrcodeurl al JSON (sin romperlo)
            IF data1 IS NULL OR LENGTH(data1) = 0 THEN
                LET data1 = "{}"
            END IF
            DISPLAY "QRCOD: ", qrurl
            IF jrespuesta.estado = "Aceptado"
                OR jrespuesta.estado = 'Aceptado Condicional'
                OR jrespuesta.estado = 'En Proceso' THEN

                -- data1 es un objeto JSON que termina en '}' ? lo recorto 1 char y agrego nuevos pares
                LET data1 =
                    data1.subString(1, LENGTH(data1) - 1),
                    ',"hash":',
                    util.JSON.stringify(xhash),
                    ',"fechaFirmaDigital":',
                    util.JSON.stringify(chFechaFirma),
                    ',"qrcodeurl":',
                    util.JSON.stringify(qrurl),
                    '}'
            ELSE
                LET data1 =
                    data1.subString(1, LENGTH(data1) - 1),
                    ',"hash":',
                    NULL,
                    ',"fechaFirmaDigital":',
                    NULL,
                    ',"qrcodeurl":',
                    NULL,
                    '}'
            END IF

        CATCH
            LET mensaje2.dgii = "Falla en el proceso del envia file"
            LET data1 = util.JSON.stringify(mensaje2)
            LET rcode = 401

        END TRY
    ELSE
        IF es_rfce THEN
            LET nombreFile = os.Path.baseName(filexml)
            -- TEngo que firmar el file original, esto se va a guardar en la ruta de files firmados
            CALL firmadocumento(filexml, tipoecf) RETURNING filefirmado
            DISPLAY "file firmado: ", filefirmado
            -- Buscar el hash en ese file firmado
            CALL getxmldata(
                filefirmado)
                RETURNING rnc_e,
                    rnc_c,
                    rnc_ex,
                    e_ncf,
                    tipoecf,
                    xfechaEmision,
                    montoTotal,
                    razonEmisor,
                    TipoIngresos,
                    TipoPago,
                    montoGravadoTotal,
                    montoGravadoI1,
                    montoGravadoI3,
                    totalITBIS,
                    totalITBIS1,
                    totalITBIS3,
                    razonComprador,
                    codigoSeguridad,
                    formaPago,
                    montoPago,
                    fechaVencimientoSecuencia,
                    DireccionComprador,
                    DireccionEmisor,
                    detalleFactura
                   DISPLAY "DATOS GETDATA: ",rnc_e,"-", rnc_c,"-", e_ncf, "-",tipoecf, "-",xfechaEmision,"-", montoTotal,
                                                          "-", razonEmisor,"-",TipoIngresos,"-",TipoPago,"-",montoGravadoTotal,
                                                           "-",montoGravadoI1,"-",montoGravadoI3,"-",totalITBIS,"-",totalITBIS1,
                                                           "-",totalITBIS3,
                                                           "-",razonComprador,"-",codigoSeguridad 
            -- Luego debo mover ese file firmado a firmados/FC

            --- Adicionar el hash en el codigo de seguridad en rfce_build_xml
            -- Anexa hash, fechaFirmaDigital y qrcodeurl al JSON (sin romperlo)
            IF montoGravadoI1 IS NULL THEN
                LET montoGravadoI1 = 0
            END IF
            IF totalITBIS3 IS NULL THEN
                LET totalITBIS3 = 0
            END IF
            IF montoExento IS NULL THEN
                LET montoExento = 0
            END IF
            IF montoGravadoI3 IS NULL THEN
                LET montoGravadoI3 = 0
            END IF

            LET rnc_comp = rnc_c

            CALL rfce_build_xml(
                tipoecf,
                e_ncf,
                tipoIngresos,
                tipoPago,
                rnc_e,
                rnc_ex,
                razonEmisor,
                xfechaEmision,
                rnc_comp,
                razonComprador,
                montoGravadoTotal,
                montoGravadoI1,
                montoGravadoI3,
                montoExento,
                totalITBIS,
                totalITBIS1,
                totalITBIS3,
                montoTotal,
                codigoSeguridad,
                formaPago,
                montoPago)
                RETURNING xml_contenido
            DISPLAY "despues de resumen: ", xml_contenido
            --- guardar el XML en el originales, no en el FC
            CALL docu.loadFromString(xml_contenido)
            CALL docu.save(filexml)
            --- ejecutar el procesoEncf para firme y envie el resumen

            CALL procesoEncf(
                filexml,
                ambiente,
                tiporecepcion,
                xsucid,
                xbodega,
                xoperacion,
                krespuesta,
                "02")
                RETURNING xhash, krespuesta, rcode, fileFirmado

            IF rcode <> 200 THEN
                RETURN rcode, krespuesta
            END IF
            -- 1) No doble-codifiques: usa el JSON nativo que devuelve DGII
            LET data1 = krespuesta

            -- 2) Persiste para auditor?a con ese mismo JSON

            CALL util.JSON.parse(krespuesta, jrespuesta)
            #      CALL persist_xml_from_file(xml_contenido, jrespuesta.trackid, xhash, data1, jrespuesta.estado)
            IF LENGTH(rnc_c) > 0 THEN
                LET rnc_comp = rnc_c
            END IF
            IF LENGTH(rnc_ex) > 0 THEN
                LET rnc_comp = rnc_ex
            END IF

            CALL qrcode(
                rnc_comp,
                rnc_e,
                e_ncf,
                xfechaEmision,
                montoTotal,
                chFechaFirma,
                codigoseguridad,
                tipoecf)
                RETURNING qrurl

            CALL insert_factura_from_xml(
                tipoecf,
                e_ncf,
                tipoIngresos,
                tipoPago,
                rnc_e,
                razonEmisor,
                xfechaEmision,
                rnc_comp,
                razonComprador,
                montoGravadoTotal,
                montoGravadoI1,
                montoGravadoI3,
                montoExento,
                totalITBIS,
                totalITBIS1,
                totalITBIS3,
                montoTotal,
                formaPago,
                montoPago,
                fechaVencimientoSecuencia,
                jrespuesta.trackid,
                codigoSeguridad,
                krespuesta,
                jrespuesta.estado,
                qrurl,
                DireccionComprador,
                chFechaFirma,
                DireccionEmisor,
                detalleFactura)

            DISPLAY "retorne: ", qrurl, " estado: ", jrespuesta.estado

            IF data1 IS NULL OR LENGTH(data1) = 0 THEN
                LET data1 = "{}"
            END IF

            IF jrespuesta.estado = "Aceptado"
                OR jrespuesta.estado = 'Aceptado Condicional'
                OR jrespuesta.estado = 'En Proceso' THEN
                -- data1 es un objeto JSON que termina en '}' ? lo recorto 1 char y agrego nuevos pares
                LET data1 =
                    data1.subString(1, LENGTH(data1) - 1),
                    ',"hash":',
                    util.JSON.stringify(codigoseguridad),
                    ',"fechaFirmaDigital":',
                    util.JSON.stringify(chFechaFirma),
                    ',"qrcodeurl":',
                    util.JSON.stringify(qrurl),
                    '}'
            ELSE
                LET data1 =
                    data1.subString(1, LENGTH(data1) - 1),
                    ',"hash":',
                    NULL,
                    ',"fechaFirmaDigital":',
                    NULL,
                    ',"qrcodeurl":',
                    NULL,
                    '}'
            END IF

        END IF
    END IF
    RETURN rcode, data1
END FUNCTION
FUNCTION guardar_ecf_proveedor(origen STRING, cliente STRING, emisor STRING, encf STRING)
    DEFINE ruta, destino STRING
    DEFINE i INTEGER
    DEFINE ok BOOLEAN
    DEFINE respuesta RECORD
        estado, rncEmisor, rncComprador, eNCF, archivo STRING
    END RECORD

    # Los identificadores forman parte de la ruta: aceptar solo digitos.
    IF cliente IS NULL OR LENGTH(cliente) = 0
        OR emisor IS NULL OR LENGTH(emisor) = 0
        OR encf IS NULL OR LENGTH(encf) <> 13 THEN
        RETURN 400, '{"error":{"code":"invalid_xml","message":"RNC o eNCF invalido"}}'
    END IF
    IF cliente MATCHES '*[^0-9]*' OR emisor MATCHES '*[^0-9]*'
        OR encf.subString(1, 1) <> 'E'
        OR encf.subString(2, 13) MATCHES '*[^0-9]*' THEN
        RETURN 400, '{"error":{"code":"invalid_xml","message":"RNC o eNCF invalido"}}'
    END IF

    LET ruta = '/home/fourjs/gas/appdata/services/', cliente CLIPPED
    TRY
        # El directorio del cliente debe existir; crear las subcarpetas faltantes.
        FOR i = 1 TO 3
            CASE i
                WHEN 1 LET ruta = ruta, '/ecf'
                WHEN 2 LET ruta = ruta, '/recibidos'
                WHEN 3 LET ruta = ruta, '/acuses'
            END CASE
            IF NOT os.Path.isDirectory(ruta) THEN
                LET ok = os.Path.mkDir(ruta)
                IF NOT ok AND NOT os.Path.isDirectory(ruta) THEN
                    RETURN 500, '{"error":{"code":"storage_error","message":"No se pudo crear la carpeta de recibidos"}}'
                END IF
            END IF
        END FOR
        LET respuesta.archivo = emisor CLIPPED, encf CLIPPED, '.xml'
        LET destino = ruta, '/', respuesta.archivo
        LET ok = os.Path.rename(origen, destino)
        IF NOT ok THEN
            # TMP y acuses pueden estar en sistemas de archivos diferentes.
            LET ok = os.Path.copy(origen, destino)
            IF ok THEN
                LET ok = os.Path.delete(origen)
            END IF
        END IF
        IF NOT ok THEN
            RETURN 500, '{"error":{"code":"storage_error","message":"No se pudo mover el XML de TMP a acuses"}}'
        END IF
    CATCH
        RETURN 500, '{"error":{"code":"storage_error","message":"Error guardando el XML recibido"}}'
    END TRY

    LET respuesta.estado = 'Recibido'
    LET respuesta.rncEmisor = emisor
    LET respuesta.rncComprador = cliente
    LET respuesta.eNCF = encf
    RETURN 200, util.JSON.stringify(respuesta)
END FUNCTION

PUBLIC FUNCTION add_fecha_hora_firma_str(p_xml, p_filexml)
    DEFINE doc xml.DomDocument
    DEFINE root xml.DomNode
    DEFINE elem xml.DomNode
    DEFINE text xml.DomNode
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
    LET fecha = CURRENT
    LET chFecha = util.Datetime.format(fecha, "%d-%m-%Y %H:%M:%S")

    -- 3) Ubicar ra?z y anexar el nuevo elemento al final
    LET root = doc.getDocumentElement()
    IF root IS NULL THEN
        DISPLAY "XML inv?lido: no se encontr? el elemento ra?z."
        RETURN NULL
    END IF

    LET elem = doc.createElement("FechaHoraFirma")
    LET text = doc.createTextNode(chFecha)
    CALL elem.appendChild(text)
    CALL root.appendChild(elem) -- lo coloca como ?ltimo hijo del root

    -- (Opcional) si deseas forzar indentaci?n/encoding, ajusta features aqu?:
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

    LET outXml = doc.saveToString() -- devuelve el XML como STRING
    RETURN outXml, chfecha
END FUNCTION
-- Lee el archivo en STRING y lo guarda con el SP
FUNCTION persist_xml_from_file(
    xml_path STRING,
    trackid VARCHAR(200),
    hash_orig CHAR(6),
    rdgii STRING,
    restado VARCHAR(50))
    DEFINE
        f STRING,
        j VARCHAR(1000)
    DEFINE
        ok SMALLINT,
        todobien BOOLEAN,
        usuario, clave VARCHAR(50)
    DEFINE doc xml.DomDocument

    LET doc = xml.DomDocument.CreateDocument("tmpfile")
    -- Carga el archivo completo (ajusta a tu utilidad de I/O si tienes wrapper propio)
    # CALL doc.load(xml_path)  -- Usa tu helper; si no tienes, lee por canal y acumula en TEXT
    # LET f = doc.saveToString()

    LET usuario = 'conectarse'
    LET clave = 'XLmmjvsd2020'

    CONNECT TO "api" USER usuario USING clave

    #PREPARE st FROM "{ call dbo.usp_SaveECF_debug(?, ?, ?, ?, ?, ?, ?) }";
    PREPARE st FROM "{ call dbo.usp_SaveECF_debug(?, ?, ?, ?, ?) }";
    LET ok = 0
    LET j = NULL
    DISPLAY "len(xml_enviado)=", LENGTH(f)

    EXECUTE st
        USING xml_path IN,
            trackid IN,
            hash_orig IN,
            rdgii IN,
            restado IN #, ok OUT, j OUT

    DISPLAY "sqlcode=",
        sqlca.sqlcode,
        " sqlstate=",
        sqlca.sqlcode,
        " errtext=",
        sqlca.sqlawarn
    DISPLAY "SP OUT ok=",
        ok,
        " len(err_json)=",
        LENGTH(j),
        " err_json=",
        j CLIPPED

    IF ok = 0 THEN
        LET todobien = FALSE
    ELSE
        LET todobien = TRUE
    END IF
    DISCONNECT CURRENT
#  RETURN todobien
END FUNCTION
FUNCTION persist_dgii_response(
    trackid STRING, http_status INTEGER, dgii_json STRING)
    DEFINE
        ok SMALLINT,
        err_json STRING,
        usuario, clave VARCHAR(50)

    LET usuario = 'conectarse'
    LET clave = 'XLmmjvsd2020'

    CONNECT TO "api" USER usuario USING clave

    PREPARE st FROM "{ call dbo.usp_SaveECF_Receipt(?, ?, ?, ?, ?) }"
    EXECUTE st
        USING trackid IN, http_status IN, dgii_json IN, ok OUT, err_json OUT
    #DISPLAY "SaveReceipt ok=", ok, " err=", err_json CLIPPED

    DISCONNECT CURRENT
END FUNCTION
FUNCTION qrcode(
    rncComprador,
    rncEmisor,
    pcodigodgii,
    xfecha,
    montoTotal,
    chfechafirmadigital,
    rhash,
    tipoencf)
    DEFINE
        pcodigodgii CHAR(13),
        dataqrcode, rncEmisor, rncComprador, rhash, chfechafirmadigital STRING,
        xfecha DATE,
        tipoencf VARCHAR(2),
        montoTotal DEC(16, 2)

    DISPLAY "QUE LLEGA: ", ambiente, "-", '-', tipoencf, "-", montoTotal
    IF ambiente = 'produccion' THEN
        IF tipoencf <> '32' THEN
            LET dataqrcode =
                'https://ecf.dgii.gov.do/ecf/consultatimbre?rncemisor=',
                rncEmisor CLIPPED,
                "&rnccomprador=",
                rncComprador CLIPPED,
                "&encf=",
                pcodigodgii CLIPPED,
                "&fechaemision=",
                xfecha USING 'dd-mm-yyyy',
                "&montototal=",
                montoTotal USING "<<<<<<<<#.##",
                "&fechafirma=",
                chfechafirmadigital,
                "&codigoseguridad=",
                rhash CLIPPED
        END IF
        IF tipoencf = '32' AND montoTotal >= 250000 THEN
            LET dataqrcode =
                'https://ecf.dgii.gov.do/ecf/consultatimbre?rncemisor=',
                rncEmisor CLIPPED,
                "&rnccomprador=",
                rncComprador CLIPPED,
                "&encf=",
                pcodigodgii,
                "&fechaemision=",
                xfecha USING 'dd-mm-yyyy',
                "&montototal=",
                montoTotal USING "<<<<<<<<#.##",
                "&fechafirma=",
                chfechafirmadigital,
                "&codigoseguridad=",
                rhash CLIPPED
        END IF
        IF tipoencf = '32' AND montoTotal < 250000 THEN
            LET dataqrcode =
                'https://fc.dgii.gov.do/ecf/consultatimbrefc?rncemisor=',
                rncEmisor CLIPPED,
                "&encf=",
                pcodigodgii CLIPPED,
                "&montototal=",
                montoTotal USING "<<<<<<<<#.##",
                "&codigoseguridad=",
                rhash CLIPPED

            #('https://fc.dgii.gov.do/testecf/consultatimbrefc?rncemisor=' +infomyempresa.rnc+ '&encf='+ECF.eNCF+'&montototal='+CurrToStr(ecf.MontoTotal)+'&codigoseguridad='+ecf.CodigoSeguridadeCF
        END IF
    END IF
    IF ambiente = 'test' THEN
        IF tipoencf <> '32' THEN
            LET dataqrcode =
                'https://ecf.dgii.gov.do/testecf/consultatimbre?rncemisor=',
                rncEmisor CLIPPED,
                "&rnccomprador=",
                rncComprador CLIPPED,
                "&encf=",
                pcodigodgii CLIPPED,
                "&fechaemision=",
                xfecha USING 'dd-mm-yyyy',
                "&montototal=",
                montoTotal USING "<<<<<<<<#.##",
                "&fechafirma=",
                chfechafirmadigital,
                "&codigoseguridad=",
                rhash CLIPPED
        END IF
        IF tipoencf = '32' AND montoTotal >= 250000 THEN
            LET dataqrcode =
                'https://ecf.dgii.gov.do/testecf/consultatimbre?rncemisor=',
                rncEmisor CLIPPED,
                "&rnccomprador=",
                rncComprador CLIPPED,
                "&encf=",
                pcodigodgii,
                "&fechaemision=",
                xfecha USING 'dd-mm-yyyy',
                "&montototal=",
                montoTotal USING "<<<<<<<<#.##",
                "&fechafirma=",
                chfechafirmadigital,
                "&codigoseguridad=",
                rhash CLIPPED
        END IF
        IF tipoencf = '32' AND montoTotal < 250000 THEN
            LET dataqrcode =
                'https://fc.dgii.gov.do/testecf/consultatimbrefc?rncemisor=',
                rncEmisor CLIPPED,
                "&encf=",
                pcodigodgii CLIPPED,
                "&montototal=",
                montoTotal USING "<<<<<<<<#.##",
                "&codigoseguridad=",
                rhash CLIPPED

            #('https://fc.dgii.gov.do/testecf/consultatimbrefc?rncemisor=' +infomyempresa.rnc+ '&encf='+ECF.eNCF+'&montototal='+CurrToStr(ecf.MontoTotal)+'&codigoseguridad='+ecf.CodigoSeguridadeCF
        END IF
    END IF
    IF ambiente = 'certificacion' THEN
        IF tipoencf <> '32' THEN
            LET dataqrcode =
                'https://ecf.dgii.gov.do/CerteCF/consultatimbre?rncemisor=',
                rncEmisor CLIPPED,
                "&rnccomprador=",
                rncComprador CLIPPED,
                "&encf=",
                pcodigodgii CLIPPED,
                "&fechaemision=",
                xfecha USING 'dd-mm-yyyy',
                "&montototal=",
                montoTotal USING "<<<<<<<<#.##",
                "&fechafirma=",
                chfechafirmadigital,
                "&codigoseguridad=",
                rhash CLIPPED
        END IF
        IF tipoencf = '32' AND montoTotal >= 250000 THEN
            LET dataqrcode =
                'https://ecf.dgii.gov.do/CerteCF/consultatimbre?rncemisor=',
                rncEmisor CLIPPED,
                "&rnccomprador=",
                rncComprador CLIPPED,
                "&encf=",
                pcodigodgii,
                "&fechaemision=",
                xfecha USING 'dd-mm-yyyy',
                "&montototal=",
                montoTotal USING "<<<<<<<<#.##",
                "&fechafirma=",
                chfechafirmadigital,
                "&codigoseguridad=",
                rhash CLIPPED
        END IF
        IF tipoencf = '32' AND montoTotal < 250000 THEN
            LET dataqrcode =
                'https://fc.dgii.gov.do/CerteCF/consultatimbrefc?rncemisor=',
                rncEmisor CLIPPED,
                "&encf=",
                pcodigodgii CLIPPED,
                "&montototal=",
                montoTotal USING "<<<<<<<<#.##",
                "&codigoseguridad=",
                rhash CLIPPED

            #('https://fc.dgii.gov.do/testecf/consultatimbrefc?rncemisor=' +infomyempresa.rnc+ '&encf='+ECF.eNCF+'&montototal='+CurrToStr(ecf.MontoTotal)+'&codigoseguridad='+ecf.CodigoSeguridadeCF
        END IF
    END IF
    RETURN dataqrcode
END FUNCTION
FUNCTION buscaAmbiente(rncEmpresa)
    DEFINE rncEmpresa, usuario, clave VARCHAR(50)

    LET usuario = 'conectarse'
    LET clave = 'XLmmjvsd2020'

    CONNECT TO "api" USER usuario USING clave

    SELECT a.tipo_operacion
        INTO ambiente
        FROM companias a
        WHERE a.rnc = rncEmpresa

    DISCONNECT CURRENT
    RETURN ambiente
END FUNCTION
