# api/insert_factura_from_xml.4gl
FUNCTION insert_factura_from_xml( tipoecf,e_ncf,tipoIngresos,tipoPago,rnc_e,razonEmisor,
                                   xfechaEmision,rnc_comp,razonComprador,montoGravadoTotal,montoGravadoI1,
                                   montoGravadoI3,montoExento,totalITBIS,totalITBIS1,totalITBIS3,
                                   montoTotal,formaPago,montoPago, fechaVencimientoSecuencia,
                                   trackid, hash , ultima_respuesta , estado,qrurl,DireccionComprador,fechaFirma,
                                   direccionEmisor,
                                   detalleFactura )
  DEFINE xml_content STRING
  DEFINE ch base.Channel
  DEFINE usuario, clave,trackid,hash,ultima_respuesta,estado,DireccionComprador STRING
  DEFINE st STRING
  DEFINE sqlcode INTEGER, errtext,LINE,
         tipoecf,e_ncf,tipoIngresos,tipoPago,rnc_e,razonEmisor,
         xfechaEmision,rnc_comp,razonComprador,montoGravadoTotal,montoGravadoI1,
         montoGravadoI3,montoExento,totalITBIS,totalITBIS1,totalITBIS3,
         montoTotal,formaPago,montoPago,qrurl,
         fechaVencimientoSecuencia,fechaFirma,direccionEmisor STRING,
         fechaEmision,fechaVencimiento DATE,
         TfechaEmision VARCHAR(10),
         i int
         
  DEFINE detalleFactura DYNAMIC ARRAY OF RECORD
      IndicadorFacturacion VARCHAR(1), 
       nombreitem VARCHAR(100),
       IndicadorBienoServicio VARCHAR(1),
       cantidadItem DEC(15,2),
       precio       DEC(16,2),
       monto        DEC(16,2)
   END RECORD   
         

DISPLAY "FECHA: ", xfechaEmision.subString(7,10),'-',xfechaEmision.subString(4,5),'-',
                       xfechaEmision.subString(1,2)     
    LET TfechaEmision = xfechaEmision.subString(7,10),'-',xfechaEmision.subString(4,5),'-',
                       xfechaEmision.subString(1,2)
    LET fechaEmision=xfechaEmision CLIPPED
    LET fechaVencimiento =   fechaVencimientoSecuencia CLIPPED
DISPLAY "LUEGO FECHA: ",XfechaEmision
DISPLAY "LUEGO FECHA FIRMA: ",fechaFirma       
    -- Conectar a SQL Server
    LET usuario = 'conectarse'
    LET clave = 'XLmmjvsd2020'
    CONNECT TO "api" USER usuario USING clave

  #  TRY
    PREPARE st FROM "INSERT INTO api_log.dbo.facturas_master
                   ([numerofactura], [TipoeCF], [eNCF], [FechaVencimientoSecuencia]
                   ,[TipoIngresos], [TipoPago], [FormaPago], [MontoPago], [RNCEmisor],DireccionEmisor
                   ,[RazonSocialEmisor], [NumeroFacturaInterna], [FechaEmision], [RNCComprador]
                   ,[RazonSocialComprador],DireccionComprador, [MontoGravadoTotal], [MontoGravadoI1]
                   
                   ,[MontoGravadoI3]
                   ,[TotalITBIS]
                   ,[TotalITBIS1]
                   ,[TotalITBIS3]
                   ,[MontoTotal]
                   ,[trackid]
                   ,[estado_dgii]
                   ,[ultima_respuesta]
                   ,[hash]
                   ,fechaFirmaDigital
                   ,[MontoExento]
                   
                   ,[fecha_crea]
                   ,qrurl)
             VALUES
                   (? ,? ,? ,?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 
                    ?, ?, ?, ?,
                    getdate(), ?)
"
    EXECUTE st USING e_ncf, tipoecf, e_ncf, fechaVencimiento, tipoIngresos, tipoPago, formaPago,
                     montoPago, rnc_e,direccionEmisor, razonEmisor, e_ncf, fechaEmision, 
                     rnc_comp, razonComprador,
                     DireccionComprador,
                     montoGravadoTotal, montoGravadoI1, montoGravadoI3, totalITBIS, totalITBIS1, totalITBIS3,
                     montoTotal, trackid, estado, ultima_respuesta, hash,fechaFirma, montoExento,qrurl

    IF sqlcode < 0 THEN
      CALL log_api_event("ERROR_SP_ECF", trackid, estado, errtext, xml_content)
    END IF

    PREPARE std FROM "INSERT INTO api_log.dbo.[facturas_detalle]
                       ([NumeroFacturaInterna]
                       ,indicadorfacturacion
                       ,indicadorbienoservicio
                       ,[nombreitem]
                       ,[cantidaditem]
                       ,[preciounitarioitem]
                       ,[montoitem]
                       ,rncEmisor)
                 VALUES
                       (?, ?, ?, ?, ?, ?, ?, ?)"

    FOR i = 1 TO detalleFactura.getLength()
       EXECUTE std USING e_ncf,detalleFactura[i].IndicadorFacturacion,detalleFactura[i].IndicadorBienoServicio,
                         detalleFactura[i].nombreitem,detalleFactura[i].cantidadItem,
                         detalleFactura[i].precio,detalleFactura[i].monto,rnc_e
    END FOR
     
    DISCONNECT CURRENT

 # CATCH
 #   DISPLAY "? Excepción inesperada al insertar factura: ", status, ", mensaje=", sqlca.sqlerrm
 #   CALL log_api_event("EXCEPCION", trackid, estado, sqlca.sqlerrm, NULL)
 # END TRY
END FUNCTION
