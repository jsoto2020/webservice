IMPORT os 
IMPORT XML 
IMPORT com 
IMPORT UTIL
FUNCTION verificar_xml(cmd1)
 
    DEFINE data_rnc,nombre_file,cmd1,nombre_file1  STRING
    DEFINE file_name CHAR(30)
   #LET cmd1 = req.readFileRequest()
        DEFINE mensaje2 RECORD
             dgii,api,url string
            
           END RECORD,
           data1 string
    DISPLAY "cmd",cmd1
    LET file_name= os.Path.baseName(cmd1)
    LET data_rnc = fgl_getenv("DATA_RNC")
   
   DISPLAY "file",file_name
    LET nombre_file = file_name[1,9]
    LET nombre_file1 = file_name clipped
    
   IF  nombre_file <> data_rnc OR LENGTH(nombre_file1) <> 26 THEN
         LET mensaje2.dgii="FILE NO ES VALIDO"
       LET data1 = util.JSON.stringify(mensaje2)
       DISPLAY "parse",data1
          RETURN 401,data1
    ELSE
        LET mensaje2.dgii="FILE VALIDO"
       LET data1 = util.JSON.stringify(mensaje2)
       DISPLAY "parse",data1
          RETURN 200,data1
    END IF 
    
END FUNCTION 