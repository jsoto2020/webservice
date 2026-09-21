
FUNCTION getxmldata(filexml)
DEFINE i, l INTEGER
   DEFINE r om.XmlReader 
   DEFINE e,tok,filexml,tipoecf,rnc_e,rnc_ex,e_ncf,rnc_c,razonEmisor,razonComprador,formaPago,
          DireccionComprador,DireccionEmisor,razonSocialComprador_fix,codigoseguridad_fix STRING,
          pfechafirmadigital,fechaEmision,fechaVencimientoSecuencia VARCHAR(50),
          montoTotal,montoGravadoTotal,montoGravadoI1,montoGravadoI3,totalITBIS,
          totalITBIS1,totalITBIS3,montoExento,montoPago DEC(16,2),
          TipoIngresos,TipoPago,idx SMALLINT,
          codigoSeguridad VARCHAR(6)
   DEFINE detalleFactura DYNAMIC ARRAY OF RECORD
      IndicadorFacturacion VARCHAR(1), 
      nombreitem VARCHAR(100),
      IndicadorBienoServicio VARCHAR(1),
      cantidadItem DEC(15,2),
      precio       DEC(16,2),
      monto        DEC(16,2)
   END RECORD   
   DEFINE a om.SaxAttributes 
DISPLAY "EL FILE QUE LLEGO: ",filexml   
   LET r = om.XmlReader.createFileReader(filexml)
   LET l = 0
   LET e = r.read()

   LET rnc_ex =null
   WHILE e IS NOT NULL
     CASE e 
       WHEN "StartDocument"
        # DISPLAY "StartDocument:"
       WHEN "StartElement"
         LET l=l+1
         #DISPLAY l SPACES, "StartElement:", r.getTagName()
         LET a = r.getAttributes()
         FOR i=1 to a.getLength()
           IF a.getName(i) = "SignatureValue" THEN
         #  DISPLAY l SPACES,"  ",
         #    a.getName(i)," = ",
          #   a.getValueByIndex(i)
          END IF   
         END FOR
       WHEN "Characters"
         
       
         IF r.getTagName() = "TipoeCF" THEN
            LET tipoecf = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "FechaHoraFirma" THEN
            LET pfechafirmadigital = r.getCharacters()
            EXIT CASE
         END IF
          IF r.getTagName() = "FechaEmision" THEN
            LET fechaEmision = r.getCharacters()
            
         END IF
        
         IF r.getTagName() = "FechaVencimientoSecuencia" THEN
            LET fechaVencimientoSecuencia = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "RazonSocialEmisor" THEN
            LET razonEmisor = r.getCharacters()
            EXIT CASE
         END IF
     
         IF r.getTagName() = "MontoTotal" THEN
            LET montoTotal = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "TipoIngresos" THEN
            LET TipoIngresos = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "TipoPago" THEN
            LET TipoPago = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "MontoGravadoTotal" THEN
            LET montoGravadoTotal = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "MontoGravadoI1" THEN
            LET montoGravadoI1 = r.getCharacters()
            EXIT CASE
         END IF

         IF r.getTagName() = "MontoGravadoI3" THEN
            LET montoGravadoI3 = r.getCharacters()
            EXIT CASE
         END IF
          IF r.getTagName() = "TotalITBIS" THEN
            LET totalITBIS = r.getCharacters()
            EXIT CASE
         END IF
          IF r.getTagName() = "TotalITBIS1" THEN
            LET totalITBIS1 = r.getCharacters()
            EXIT CASE
         END IF
          IF r.getTagName() = "TotalITBIS3" THEN
            LET totalITBIS3 = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "RazonSocialComprador" THEN
            LET razonComprador = r.getCharacters()
            CALL sus_caracter(razonComprador) RETURNING razonSocialComprador_fix
            LET razonComprador = razonSocialComprador_fix
            EXIT CASE
         END IF
         IF r.getTagName() = "SignatureValue" THEN
            LET codigoSeguridad = r.getCharacters()
            CALL sus_caracter(codigoSeguridad) RETURNING codigoseguridad_fix
            LET codigoSeguridad = codigoseguridad_fix.trim()
            EXIT CASE
         END IF
         IF r.getTagName() = "RNCEmisor" THEN
            LET rnc_e = r.getCharacters()
            EXIT CASE
         END IF
            IF r.getTagName() = "IdentificadorExtranjero" THEN
            LET rnc_ex = r.getCharacters()
            EXIT CASE
         END IF
      
         IF r.getTagName() = "FormaPago" THEN
            LET formaPago = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "MontoPago" THEN
            LET montoPago = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "eNCF" THEN
            LET e_ncf = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "RNCComprador" THEN
            LET rnc_c = r.getCharacters()
            EXIT CASE
         END IF
         
         IF r.getTagName() = "DireccionComprador" THEN
            LET DireccionComprador = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "DireccionEmisor" THEN
            LET DireccionEmisor = r.getCharacters()
            EXIT CASE
         END IF
         
         IF r.getTagName() = "NumeroLinea" THEN
            LET idx = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "NombreItem" THEN
            LET detalleFactura[idx].nombreitem = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "CantidadItem" THEN
            LET detalleFactura[idx].cantidadItem = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "PrecioUnitarioItem" THEN
            LET detalleFactura[idx].precio = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "MontoItem" THEN
            LET detalleFactura[idx].monto = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "IndicadorFacturacion" THEN
            LET detalleFactura[idx].IndicadorFacturacion = r.getCharacters()
            EXIT CASE
         END IF
         IF r.getTagName() = "IndicadorBienoServicio" THEN
            LET detalleFactura[idx].IndicadorBienoServicio = r.getCharacters()
            EXIT CASE
         END IF
         
       WHEN "SkippedEntity"
        # DISPLAY "Entity:'",r.skippedEntity(),"'"
       WHEN "EndElement"
        # DISPLAY l SPACES, "EndElement:", r.getTagName()
         LET l=l-1
       WHEN "EndDocument"
        # DISPLAY "EndDocument:"
       OTHERWISE
        # DISPLAY "Invalid event: ",e 
     END CASE
     LET e=r.read()
   END WHILE
   DISPLAY "EN GETXML DAta detalles: ",rnc_e
{   FOR i = 1 TO idx
      DISPLAY "DATA: ",detalleFactura[i].nombreitem , "-",detalleFactura[i].cantidadItem,"-",
      detalleFactura[i].precio
   END FOR
}   RETURN rnc_e,rnc_c,rnc_ex,e_ncf,tipoecf,fechaEmision,montoTotal,
          razonEmisor,TipoIngresos,TipoPago,montoGravadoTotal,
          montoGravadoI1,montoGravadoI3,totalITBIS,totalITBIS1,
          totalITBIS3,
          razonComprador,codigoSeguridad,formaPago,montoPago,
          fechaVencimientoSecuencia,DireccionComprador,
          DireccionEmisor,detalleFactura
          
END FUNCTION
