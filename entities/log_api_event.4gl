# api/log_api_event.4gl
FUNCTION log_api_event(evento STRING, trackid STRING, estado STRING, mensaje STRING, xml_data STRING)
  DEFINE stmt STRING
  DEFINE maxlen_xml INTEGER = 1000  -- truncate XML if needed

  IF xml_data IS NOT NULL AND LENGTH(xml_data) > maxlen_xml THEN
    LET xml_data = xml_data.subString(1, maxlen_xml)
  END IF

  LET stmt = "INSERT INTO log_api_eventos (evento, trackid, estado, mensaje, xml_recortado, fecha) VALUES (?,?,?,?,?,CURRENT_TIMESTAMP)"
  PREPARE s FROM stmt
  EXECUTE s USING evento, trackid, estado, mensaje, xml_data
  DISPLAY "? Log insertado para evento: ", evento
END FUNCTION
