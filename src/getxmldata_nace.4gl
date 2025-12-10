
FUNCTION getxmldata(filexml)
DEFINE i, l INTEGER
   DEFINE r om.XmlReader 
   DEFINE e,tok,filexml,tipoecf,rnc_e,e_ncf,rnc_c,razonEmisor,razonComprador,formaPago STRING,
          pfechafirmadigital,fechaEmision VARCHAR(50),
          montoTotal,montoGravadoTotal,montoGravadoI1,montoGravadoI3,totalITBIS,
          totalITBIS1,totalITBIS3,montoExento,montoPago DEC(16,2),
          TipoIngresos,TipoPago SMALLINT,
          codigoSeguridad VARCHAR(6)
          
   DEFINE a om.SaxAttributes 
   
   LET r = om.XmlReader.createFileReader(filexml)
   LET l = 0
   LET e = r.read()
DISPLAY "EL FILE QUE LLEGO: ",filexml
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
         IF r.getTagName() = "RazonSocialEmisor" THEN
            LET razonEmisor = r.getCharacters()
            
         END IF
     
         IF r.getTagName() = "MontoTotal" THEN
            LET montoTotal = r.getCharacters()
            
         END IF
         IF r.getTagName() = "TipoIngresos" THEN
            LET TipoIngresos = r.getCharacters()
            
         END IF
         IF r.getTagName() = "TipoPago" THEN
            LET TipoPago = r.getCharacters()
            
         END IF
         IF r.getTagName() = "MontoGravadoTotal" THEN
            LET montoGravadoTotal = r.getCharacters()
            
         END IF
         IF r.getTagName() = "MontoGravadoI1" THEN
            LET montoGravadoI1 = r.getCharacters()
            
         END IF

         IF r.getTagName() = "MontoGravadoI3" THEN
            LET montoGravadoI3 = r.getCharacters()
            
         END IF
          IF r.getTagName() = "TotalITBIS" THEN
            LET totalITBIS = r.getCharacters()
            
         END IF
          IF r.getTagName() = "TotalITBIS1" THEN
            LET totalITBIS1 = r.getCharacters()
            
         END IF
          IF r.getTagName() = "TotalITBIS3" THEN
            LET totalITBIS3 = r.getCharacters()
            
         END IF
         IF r.getTagName() = "RazonSocialComprador" THEN
            LET razonComprador = r.getCharacters()
            
         END IF
         IF r.getTagName() = "SignatureValue" THEN
            LET codigoSeguridad = r.getCharacters()
            
         END IF
         IF r.getTagName() = "RNCEmisor" THEN
            LET rnc_e = r.getCharacters()
            
         END IF
         IF r.getTagName() = "FormaPago" THEN
            LET formaPago = r.getCharacters()
            
         END IF
         IF r.getTagName() = "MontoPago" THEN
            LET montoPago = r.getCharacters()
            
         END IF
         IF r.getTagName() = "eNCF" THEN
            LET e_ncf = r.getCharacters()
            
         END IF
         IF r.getTagName() = "RNCComprador" THEN
            LET rnc_c = r.getCharacters()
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
   DISPLAY "EN GETXML DATA codigo seg:",rnc_c,"-",codigoseguridad
   RETURN rnc_e,rnc_c,e_ncf,tipoecf,fechaEmision,montoTotal,
          razonEmisor,TipoIngresos,TipoPago,montoGravadoTotal,
          montoGravadoI1,montoGravadoI3,totalITBIS,totalITBIS1,
          totalITBIS3,
          razonComprador,codigoSeguridad,formaPago,montoPago
          
END FUNCTION
