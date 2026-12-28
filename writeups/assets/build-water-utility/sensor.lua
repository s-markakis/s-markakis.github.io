-- the smallest Snort 3 config for the Modbus sensor: put the interface in place of -r and add your logger
PLC, SCADA = '10.1.0.0/21', '10.2.0.10/31'
stream = { }
stream_tcp = { }
modbus = { }
binder = { { when = { proto = 'tcp', ports = '502', role = 'server' }, use = { type = 'modbus' } } }
ips = { include = 'sensor.rules', variables = { nets = { PLC = PLC, SCADA = SCADA }, ports = { } } }
