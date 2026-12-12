# Genera, a partir de Fermentador_M340.st, los ficheros importables de Control Expert:
#   Fermentador_M340.XST  seccion ST + variables    Fermentador_M340.XSY  solo variables
# y los valida con los esquemas XSD de la instalacion.
param([string]$Esquemas = '')
$ErrorActionPreference = 'Stop'
$st = [IO.File]::ReadAllText("$PSScriptRoot\Fermentador_M340.st")

# nombre | tipo | direccion | valor inicial | comentario
$tabla = @'
Marcha|EBOOL|%M100||S1 marcha, 1 = pulsado
Paro|EBOOL|%M101||S0 paro, 1 = peticion de paro
FinS|EBOOL|%M102||SF1 fin biologico, S <= 0.001 S0
FlujoOK|EBOOL|%M103||FS1 caudal presente en la chaqueta
PermFrio|EBOOL|%M104||Permiso de presion y grupo frigorifico
FbVent|EBOOL|%M105||Auxiliar KM2 ventilador confirmado
FbBomba|EBOOL|%M106||Auxiliar KM3 bomba confirmada
SegOK|EBOOL|%M107||Permiso general y sobrecargas sanos
Comp|EBOOL|%M110||KM1 compresor
Activo|EBOOL|%M111||Lote en marcha
VentCond|EBOOL|%M112||KM2 ventilador del condensador
BombaGlicol|EBOOL|%M113||KM3 bomba de glicol
Fallo|EBOOL|%M114||Alarma memorizada
Tb100|INT|%MW300||TT1 cerveza, centesimas de C
Tg100|INT|%MW301||TT2 glicol, centesimas de C
Ta100|INT|%MW302||Ambiente, centesimas de C
Qfer10|INT|%MW303||Calor de fermentacion, decimas de W
K|INT|%MW304||Reloj virtual 0..28800, 30 s por paso
Val1000|INT|%MW310||V1 mezcladora, 0..1000
Ref100|INT|%MW311||Consigna, centesimas de C
Etapa|INT|%MW312||0 reposo 1 fermenta 2 rampa 3 mantiene 4 fin 5 fallo
Ack|INT|%MW313||Ultima muestra procesada
Inicio|BOOL|||Arranque valido del lote
Paso|BOOL|||Nueva muestra valida
Vencio|BOOL|||Vigilancia de comunicaciones vencida
Circula|BOOL|||Circulacion confirmada
VioFlujo|BOOL|||Hubo circulacion en el lote
F1|BOOL|||Fallo de permisos o comunicacion
F2|BOOL|||Fallo de circulacion
F3|BOOL|||Fallo de ventilador
Dem|BOOL|||Demanda de frio del deposito
OnAnt|BOOL|||Comp en el ciclo anterior
Calcula|BOOL|||Habilita calculo termico y PI
Integrar|BOOL|||Permiso anti-windup
K0|INT|||Muestra de inicio de la rampa
Ult|INT|||Muestra de la ultima conmutacion de KM1
Kv|INT|||Muestra de la peticion al ventilador
Pend|REAL|||Pendiente de consigna, C/s
Ref|REAL|||Consigna, C
Tb|REAL|||Cerveza, C
Tg|REAL|||Glicol, C
Ta|REAL|||Ambiente, C
Qf|REAL|||Calor de fermentacion, W
Err|REAL|||Error Tb - Ref, C
TinMin|REAL|||Entrada minima a la chaqueta, C
D|REAL|||Salto termico disponible, C
Qmax|REAL|||Capacidad maxima de la chaqueta, W
FF|REAL|||Compensacion, W
Qraw|REAL|||Demanda sin limitar, W
Integ|REAL|||Acumulador integral, C s
Q|REAL|||Demanda limitada, W
Alfa|REAL|||Fraccion de glicol frio, 0..1
G|REAL|||Factor intermedio de Alfa
Cd|REAL||674.07434|Caudal por calor especifico, W/K
Ef|REAL||0.26768047|Efectividad de la chaqueta
Vigila|TON|||Vigilancia PC/PLC de 5 s
FlancoMarcha|R_TRIG|||Flanco ascendente de Marcha
'@
$vars = $tabla -split "`r?`n" | Where-Object { $_ } | ForEach-Object { $c = $_.Split('|'); [pscustomobject]@{ n = $c[0]; t = $c[1]; a = $c[2]; i = $c[3]; c = $c[4] } }

# Todo identificador del programa debe estar declarado, y al reves
$limpio = [regex]::Replace($st, '(?s)\(\*.*?\*\)', ' ')
$limpio = $limpio -replace '%S13|T#5s|\.Q\b|\b(CLK|IN|PT)\s*:=', ' '
$reserv = 'IF THEN END_IF AND OR NOT TRUE FALSE MAX MIN LIMIT INT_TO_REAL REAL_TO_INT'.Split(' ')
$usadas = [regex]::Matches($limpio, '\b[A-Za-z_]\w*\b') | ForEach-Object { $_.Value } | Where-Object { $_ -cnotin $reserv } | Sort-Object -Unique
$sin = $usadas | Where-Object { $_ -cnotin $vars.n }; $sobran = $vars.n | Where-Object { $_ -cnotin $usadas }
if ($sin -or $sobran) { throw "Sin declarar: $sin / sin usar: $sobran" }

function Escribir($raiz, $ruta, [bool]$programa) {
  $cfg = New-Object Xml.XmlWriterSettings; $cfg.Indent = $true; $cfg.Encoding = New-Object Text.UTF8Encoding $false
  $w = [Xml.XmlWriter]::Create($ruta, $cfg)
  $w.WriteStartDocument($true); $w.WriteStartElement($raiz)
  $w.WriteStartElement('fileHeader'); $w.WriteAttributeString('company', 'Schneider Automation'); $w.WriteAttributeString('product', 'Control Expert V16.2')
  $w.WriteAttributeString('content', $(if ($programa) { 'ST source file' } else { 'Variable source file' })); $w.WriteEndElement()
  $w.WriteStartElement('contentHeader'); $w.WriteAttributeString('name', 'Fermentador_M340'); $w.WriteAttributeString('version', '0.0.1'); $w.WriteEndElement()
  if ($programa) {
    $w.WriteStartElement('program')
    $w.WriteStartElement('identProgram'); $w.WriteAttributeString('name', 'Fermentador'); $w.WriteAttributeString('type', 'section'); $w.WriteAttributeString('task', 'MAST'); $w.WriteEndElement()
    $w.WriteElementString('STSource', ($st -replace "`r`n", "`n")); $w.WriteEndElement()
  }
  $w.WriteStartElement('dataBlock')
  foreach ($v in $vars) {
    $w.WriteStartElement('variables'); $w.WriteAttributeString('name', $v.n); $w.WriteAttributeString('typeName', $v.t)
    if ($v.a) { $w.WriteAttributeString('topologicalAddress', $v.a) }
    $w.WriteElementString('comment', $v.c)
    if ($v.i) { $w.WriteStartElement('variableInit'); $w.WriteAttributeString('value', $v.i); $w.WriteEndElement() }
    $w.WriteEndElement() }
  $w.WriteEndElement(); $w.WriteEndElement(); $w.WriteEndDocument(); $w.Close()
}
function Validar($ruta, $xsd) {
  $s = New-Object Xml.XmlReaderSettings; $s.ValidationType = 'Schema'
  $s.Schemas.XmlResolver = New-Object Xml.XmlUrlResolver
  [void]$s.Schemas.Add($null, (Join-Path $Esquemas $xsd))
  $r = [Xml.XmlReader]::Create($ruta, $s)
  try { while ($r.Read()) {} } finally { $r.Close() }
  "$(Split-Path $ruta -Leaf): valido segun $xsd"
}
Escribir 'STExchangeFile' "$PSScriptRoot\Fermentador_M340.XST" $true
Escribir 'VariablesExchangeFile' "$PSScriptRoot\Fermentador_M340.XSY" $false
"$($vars.Count) variables, todas usadas y declaradas"
if ($Esquemas -and (Test-Path -LiteralPath $Esquemas)) { Validar "$PSScriptRoot\Fermentador_M340.XST" 'STExchangeFile.xsd'; Validar "$PSScriptRoot\Fermentador_M340.XSY" 'VariablesExchangeFile.xsd' }
