# generar_escena.ps1 - Crea Fermentador_M340.factoryio a partir de escenas de Factory I/O 2.5.10.
# Solo lee las escenas de fabrica; escribe en esta carpeta y en Documentos\Factory IO\My Scenes.
# Si la escena ya existe en My Scenes no la pisa, salvo con -Reemplazar.
param([switch]$Reemplazar)
$ErrorActionPreference = 'Stop'
$fab = 'C:\Program Files (x86)\Real Games\Factory IO\Scenes'
function Abrir($n) { $x = New-Object xml; $x.Load("$fab\$n.factoryio"); $x }
$e = Abrir 'Level Control'          # base: tanque, tablero, botones, displays
$s = Abrir 'Sorting by Weight'      # emergencia y selector
$v = Abrir 'Elevator (Advanced)'    # piloto y baliza
$raiz = $e.DocumentElement

# Plantillas
$pl = @{}
foreach ($n in 'Tank','ElectricSwitchboard','Column','DigitalDisplay','StartPushButton','ResetPushButton') {
  $pl[$n] = ($raiz.SelectNodes('Object') | Where-Object { $_.Proxy.PrefabName -eq $n } | Select-Object -First 1).CloneNode($true) }
foreach ($n in 'EmergencyStopButton','Selector') {
  $pl[$n] = $e.ImportNode(($s.DocumentElement.SelectNodes('Object') | Where-Object { $_.Proxy.PrefabName -eq $n } | Select-Object -First 1), $true) }
foreach ($n in 'LightIndicator','WarningLight') {
  $pl[$n] = $e.ImportNode(($v.DocumentElement.SelectNodes('Object') | Where-Object { $_.Proxy.PrefabName -eq $n } | Select-Object -First 1), $true) }
foreach ($ob in @($raiz.SelectNodes('Object'))) { [void]$raiz.RemoveChild($ob) }
$antes = $raiz.SelectSingleNode('Instructor')

$indice = @{}; $dirs = @{}; $clave = @{}         # clave[nombre de la etiqueta] = Key
function Poner($prefab, $x, $y, $z, [string[]]$nombres, $color = $null) {
  $o = $pl[$prefab].CloneNode($true)
  $o.SetAttribute('GroupKey', '00000000-0000-0000-0000-000000000000')
  $o.Proxy.SetAttribute('Key', [guid]::NewGuid().ToString())
  $pos = $o.Proxy.SelectSingleNode('Position')
  $pos.SetAttribute('X', "$x"); $pos.SetAttribute('Y', "$y"); $pos.SetAttribute('Z', "$z")
  $io = @($o.SelectNodes('.//*[@Address]'))
  if ($io.Count -ne $nombres.Count) { throw "$prefab tiene $($io.Count) senales, se dieron $($nombres.Count)" }
  if ($io.Count) { $indice[$prefab] = 1 + [int]$indice[$prefab]; $o.SelectSingleNode('ComponentIO').SetAttribute('Index', "$($indice[$prefab])") }
  if ($null -ne $color) { $o.SelectSingleNode('ComponentIO').SetAttribute('Color', "$color") }
  for ($i = 0; $i -lt $io.Count; $i++) {
    $k = [guid]::NewGuid().ToString()
    $ty = $io[$i].LocalName; $io[$i].SetAttribute('Address', "$([int]$dirs[$ty])"); $dirs[$ty] = 1 + [int]$dirs[$ty]   # unica por tipo
    $io[$i].SetAttribute('Name', $nombres[$i]); $io[$i].SetAttribute('Key', $k); $clave[$nombres[$i]] = $k }
  [void]$raiz.InsertBefore($o, $antes)
}

# Tanques
Poner 'Tank' 270 18 140 @('Nivel cerveza','Caudal salida cerveza','Llenado cerveza MW320','Vaciado cerveza')
Poner 'Tank' 270 18 108 @('Nivel glicol','Caudal salida glicol','Llenado glicol MW321','Vaciado glicol')
# Tablero
Poner 'ElectricSwitchboard' 283 12 154 @()
Poner 'Column' 282 8 154 @()
Poner 'EmergencyStopButton' 285 14 153 @('Emergencia M98')
Poner 'WarningLight' 283 16 154 @('FALLO M114')
Poner 'Selector' 285 14 155 @('Corte de caudal M97','Caudal normal')
Poner 'StartPushButton' 285 13 153 @('Marcha M100','Activo M111')
Poner 'ResetPushButton' 285 13 154 @('Paro M101','Luz Paro') 1
Poner 'ResetPushButton' 285 13 155 @('Reset lote M99','Luz Reset')
Poner 'LightIndicator' 285 12 153 @('KM1 Compresor M110') 0
Poner 'LightIndicator' 285 12 154 @('KM2 Ventilador M112') 0
Poner 'LightIndicator' 285 12 155 @('KM3 Bomba glicol M113') 0
Poner 'DigitalDisplay' 285 11 153 @('Tb x100 MW300')
Poner 'DigitalDisplay' 285 11 154 @('Tg x100 MW301')
Poner 'DigitalDisplay' 285 11 155 @('Consigna x100 MW311')
Poner 'DigitalDisplay' 285 10 153 @('V1 por mil MW310')
Poner 'DigitalDisplay' 285 10 154 @('Etapa MW312')
Poner 'DigitalDisplay' 285 10 155 @('Muestra K MW304')

# Controladores: se vacian los 16 y se configura Modbus TCP/IP Client
foreach ($d in $raiz.Drivers.ChildNodes) {
  foreach ($h in @($d.ChildNodes)) { if ($h.HasAttribute('PointIOKey')) { [void]$d.RemoveChild($h) } } }
$raiz.SelectSingleNode('Drivers').SetAttribute('CurrentDriver','256')   # Modbus TCP/IP Client
$mb = $raiz.Drivers.SelectSingleNode('ModbusTCPClient')
$cnt = $mb.SelectSingleNode('PointIOCount'); $off = $mb.SelectSingleNode('PointIOOffset'); $prop = $mb.SelectSingleNode('Properties')
$cnt.SetAttribute('BitInputCount','5');      $off.SetAttribute('BitInputOffset','97')       # escribe %M97..101
$cnt.SetAttribute('BitOutputCount','5');     $off.SetAttribute('BitOutputOffset','110')     # lee %M110..114
$cnt.SetAttribute('NumericInputCount','2');  $off.SetAttribute('NumericInputOffset','330')  # escribe %MW330..331
$cnt.SetAttribute('NumericOutputCount','22');$off.SetAttribute('NumericOutputOffset','300') # lee %MW300..321
$prop.SetAttribute('ReadCoils','True'); $prop.SetAttribute('ReadHoldingRegisters','True'); $prop.SetAttribute('ScaleFactor','100')
function Cablear($ranura, $nombre) { $n = $e.CreateElement($ranura); $n.SetAttribute('PointIOKey', $clave[$nombre]); [void]$mb.InsertBefore($n, $prop) }
Cablear 'BitInput0' 'Corte de caudal M97'
Cablear 'BitInput1' 'Emergencia M98'
Cablear 'BitInput2' 'Reset lote M99'
Cablear 'BitInput3' 'Marcha M100'
Cablear 'BitInput4' 'Paro M101'
Cablear 'BitOutput0' 'KM1 Compresor M110'
Cablear 'BitOutput1' 'Activo M111'
Cablear 'BitOutput2' 'KM2 Ventilador M112'
Cablear 'BitOutput3' 'KM3 Bomba glicol M113'
Cablear 'BitOutput4' 'FALLO M114'
Cablear 'NumericInput0' 'Nivel cerveza'
Cablear 'NumericInput1' 'Nivel glicol'
Cablear 'NumericOutput0' 'Tb x100 MW300'
Cablear 'NumericOutput1' 'Tg x100 MW301'
Cablear 'NumericOutput4' 'Muestra K MW304'
Cablear 'NumericOutput10' 'V1 por mil MW310'
Cablear 'NumericOutput11' 'Consigna x100 MW311'
Cablear 'NumericOutput12' 'Etapa MW312'
Cablear 'NumericOutput20' 'Llenado cerveza MW320'
Cablear 'NumericOutput21' 'Llenado glicol MW321'

$raiz.SetAttribute('Type', 'MySavedScene'); $raiz.SetAttribute('Version', '2.5.10')
$raiz.SelectSingleNode('Description').SetAttribute('Data', 'Fermentador con bomba de calor. Control: Ladder M340 por Modbus TCP. Planta: MATLAB (puente_factoryio.m).')
$salida = Join-Path $PSScriptRoot 'Fermentador_M340.factoryio'
$cfg = New-Object Xml.XmlWriterSettings; $cfg.Indent = $true; $cfg.OmitXmlDeclaration = $true; $cfg.Encoding = New-Object Text.UTF8Encoding $true
$w = [Xml.XmlWriter]::Create($salida, $cfg); $e.Save($w); $w.Close()
$mis = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Factory IO\My Scenes\Fermentador_M340.factoryio'
if ((Test-Path $mis) -and -not $Reemplazar) { Write-Host "Ya existe $mis (usar -Reemplazar)" } else { Copy-Item $salida $mis -Force; Write-Host "Escena en $mis" }
Write-Host "Objetos: $($raiz.SelectNodes('Object').Count)  Senales: $($clave.Count)"
