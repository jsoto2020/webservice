{ ecf_types.inc - tipos compartidos entre el bridge y generafilexml }

PUBLIC TYPE documento_encabezado RECORD

     tipoEcf,eNcf,indicadorMontoGravado,tipoPago,fechaLimitePago,FormadePAgo,montoPago,FechaVencimientoSecuencia,
         rncEmisor,razonSocialEmisor,direccionEmisor,Municipio,Provincia,telefonoEmisor,
         correoEmisor,webSite,codigoVendedor,numeroFacturaInterna,numeroPedidoInterno,
         fechaEmision,rncComprador,razonSocialComprador,montoGravadoTotal,montoGravadoI1,
         montoGravadoI2,montoGravadoI3,montoExento,itbis1,itbis2,itbis3,totalItbis,totalItbis1,
         totalItbis2,totalItbis3,montoTotal,tipoIngreso,terminoPago,TipoCuentaPago,NumeroCuentaPago,IdentificadorExtranjero,
         contactoComprador,CorreoComprador,DireccionComprador,MunicipioComprador,ProvinciaComprador,FechaEntrega,FechaOrdenCompra,
         NumeroOrdenCompra,CodigoInternoComprador,
         nombreFile,IndicadorNotaCredito,NCFmodificado,codigoModificacion,fechaNCFmodificado
         STRING
     
END RECORD

PUBLIC TYPE documento_Detalle RECORD
     indicadorFacturacion,nombreItem,indicadorBienoServicio,cantidadItem,precioUnitarioItem,
     montoItem STRING,
     DescripcionItem VARCHAR(1000),
     NumeroLinea int

END RECORD
