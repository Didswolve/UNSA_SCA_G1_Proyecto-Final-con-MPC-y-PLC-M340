# Genera MPC_M340.XST (secciones MPC_Datos y MPC_Control + variables) para importar en
# Control Expert, y lo valida con el esquema XSD de la instalacion.
# -Base/-Salida: otra configuracion, p. ej. la leida del PLC real:
#   .\generar_importable.ps1 -Base base_plc_real.ZEF -Salida MPC_M340_real.ZEF
param([string]$Esquemas = '',
  [string]$Base = 'base_proyecto.ZEF', [string]$Salida = 'MPC_M340.ZEF')
$ErrorActionPreference = 'Stop'
$secciones = 'MPC_Datos', 'MPC_Control'
$st = @{}; foreach ($s in $secciones) { $st[$s] = [IO.File]::ReadAllText("$PSScriptRoot\$s.st") -replace "`r`n", "`n" }

# nombres separados por espacios | tipo | direccion | comentario
$tabla = @'
Marcha|EBOOL|%M100|Pulsador de marcha
Paro|EBOOL|%M101|Peticion de paro
FinS|EBOOL|%M102|Azucar agotado, S <= 0.001 S0
FlujoOK|EBOOL|%M103|Caudal presente en la chaqueta
PermFrio|EBOOL|%M104|Permiso del grupo frigorifico
FbVent|EBOOL|%M105|Ventilador confirmado
FbBomba|EBOOL|%M106|Bomba de glicol confirmada
SegOK|EBOOL|%M107|Seguridad y sobrecargas sanas
Comp|EBOOL|%M110|Permiso de marcha del compresor
Activo|EBOOL|%M111|Lote en marcha
VentCond|EBOOL|%M112|Ventilador del condensador
BombaGlicol|EBOOL|%M113|Bomba de glicol
Fallo|EBOOL|%M114|Alarma memorizada
Tb1000|INT|%MW300|Cerveza, milesimas de C
Tg1000|INT|%MW301|Glicol, milesimas de C
K|INT|%MW302|Reloj virtual 0..28800, 30 s por muestra
Val100k|INT|%MW310|Mezcladora, cienmilesimas
Pot10|INT|%MW311|Potencia del compresor, decimas de W
Etapa|INT|%MW312|0 reposo 1 fermenta 2 rampa 3 mantiene 4 fin 5 fallo
Ack|INT|%MW313|Ultima muestra calculada
Rg1000|INT|%MW314|Consigna de glicol, milesimas de C
Ref1000|INT|%MW315|Consigna de cerveza, milesimas de C
Qd10|INT|%MW316|Calor estimado por el observador, decimas de W
TMax|INT|%MW317|Duracion maxima de la tarea MAST, ms
DatosOK Inicio Ocupado VioCampo Circula CampoOK Nueva F1 F2 F3|BOOL||Logica interna
i j b K0 KRampa Barrido TbAnt TgAnt|INT||Indices y memorias
Tb Tg Ref e1 e2 Qmax suma Qj QjObj Rg RgObj Praw Pot PotN Alfa Gm|REAL||Calculo
hDk cPh0 cPs cPmax cDP cHuQ cHuR cDRg cTb0 cTg0 cQj0 cPm0 cCd cEf|REAL||Constante de MPC_Datos
xo xt xd|ARRAY[0..4] OF REAL||Observador
xk xn|ARRAY[0..3] OF REAL||Estados del H infinito
hBk hCk hAw|ARRAY[0..3] OF REAL||H infinito
xp z mf li ls mFe mDi|ARRAY[0..9] OF REAL||MPC
rf|ARRAY[0..23] OF REAL||Referencia futura menos cerveza
mH mHx|ARRAY[0..9,0..9] OF REAL||Matriz del MPC
mHr|ARRAY[0..9,0..23] OF REAL||Matriz del MPC
oA|ARRAY[0..4,0..4] OF REAL||Matriz del observador menos identidad
oB oL|ARRAY[0..4,0..1] OF REAL||Matriz del observador
hAk|ARRAY[0..3,0..3] OF REAL||Matriz del H infinito
Vigila|TON||Vigilancia de comunicacion, 5 s
Espera|TON||Espera de bomba y ventilador, 3 s
FlancoMarcha|R_TRIG||Flanco de marcha
'@
$vars = $tabla -split "`r?`n" | Where-Object { $_ } | ForEach-Object { $c = $_.Split('|'); foreach ($n in $c[0].Split(' ')) { [pscustomobject]@{ n = $n; t = $c[1]; a = $c[2]; c = $c[3] } } }

# Control Expert no distingue mayusculas: ningun nombre puede repetirse
$rep = $vars | Group-Object { $_.n.ToLower() } | Where-Object Count -gt 1
if ($rep) { throw "Nombres repetidos: $($rep.Name)" }
# Todo identificador debe estar declarado y escrito igual, y toda variable usada
$limpio = [regex]::Replace(($st.Values -join "`n"), '(?s)\(\*.*?\*\)', ' ')
$limpio = $limpio -replace '%SW?\d+|T#\ds|\.Q\b|\b(CLK|IN|PT)\s*:=|\d+\.\d+E[+-]\d+', ' '
$reserv = 'IF THEN END_IF FOR TO DO END_FOR AND OR NOT MOD TRUE FALSE MAX MIN LIMIT INT_TO_REAL REAL_TO_INT'.Split(' ')
$usadas = [regex]::Matches($limpio, '\b[A-Za-z_]\w*\b') | ForEach-Object { $_.Value } | Where-Object { $_ -cnotin $reserv } | Sort-Object -Unique -CaseSensitive
$sin = $usadas | Where-Object { $_ -cnotin $vars.n }; $sobran = $vars.n | Where-Object { $_ -cnotin $usadas }
if ($sin -or $sobran) { throw "Sin declarar: $sin / sin usar: $sobran" }

$ruta = "$PSScriptRoot\MPC_M340.XST"
$cfg = New-Object Xml.XmlWriterSettings; $cfg.Indent = $true; $cfg.Encoding = New-Object Text.UTF8Encoding $false
$w = [Xml.XmlWriter]::Create($ruta, $cfg)
function Elemento($nombre, $atributos) { $w.WriteStartElement($nombre); foreach ($k in $atributos.Keys) { $w.WriteAttributeString($k, $atributos[$k]) } }
$w.WriteStartDocument($true); $w.WriteStartElement('STExchangeFile')
Elemento 'fileHeader' ([ordered]@{ company = 'Schneider Automation'; product = 'Control Expert V16.2'; content = 'ST source file' }); $w.WriteEndElement()
Elemento 'contentHeader' ([ordered]@{ name = 'MPC_M340'; version = '0.0.1' }); $w.WriteEndElement()
foreach ($s in $secciones) {
  $w.WriteStartElement('program')
  Elemento 'identProgram' ([ordered]@{ name = $s; type = 'section'; task = 'MAST' }); $w.WriteEndElement()
  $w.WriteElementString('STSource', $st[$s]); $w.WriteEndElement()
}
$w.WriteStartElement('dataBlock')
foreach ($v in $vars) {
  Elemento 'variables' ([ordered]@{ name = $v.n; typeName = $v.t })
  if ($v.a) { $w.WriteAttributeString('topologicalAddress', $v.a) }
  $w.WriteElementString('comment', $v.c); $w.WriteEndElement()
}
$w.WriteEndElement(); $w.WriteEndElement(); $w.WriteEndDocument(); $w.Close()
"MPC_M340.XST: $($vars.Count) variables, todas usadas y declaradas"
if ($Esquemas -and (Test-Path -LiteralPath $Esquemas)) {
  $x = New-Object Xml.XmlReaderSettings; $x.ValidationType = 'Schema'; $x.Schemas.XmlResolver = New-Object Xml.XmlUrlResolver
  [void]$x.Schemas.Add($null, (Join-Path $Esquemas 'STExchangeFile.xsd'))
  $r = [Xml.XmlReader]::Create($ruta, $x); try { while ($r.Read()) {} } finally { $r.Close() }
  'Valido segun STExchangeFile.xsd'
}

# Proyecto completo: base_proyecto.ZEF (misma CPU y configuracion) con el programa y las
# variables del MPC en lugar del PI. Se abre en Control Expert con File > Open.
$origen = "$PSScriptRoot\$Base"; $zef = "$PSScriptRoot\$Salida"
if (Test-Path $origen) {
  Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
  Copy-Item $origen $zef -Force
  $zip = [IO.Compression.ZipFile]::Open($zef, 'Update')
  try {
    $e = $zip.GetEntry('unitpro.xef'); $r = New-Object IO.StreamReader($e.Open()); $xml = $r.ReadToEnd(); $r.Close()
    $d = New-Object Xml.XmlDocument; $d.PreserveWhitespace = $true; $d.LoadXml($xml)
    $n = New-Object Xml.XmlDocument; $n.PreserveWhitespace = $true; $n.Load($ruta)
    $raiz = $d.DocumentElement
    [void]$raiz.ReplaceChild($d.ImportNode($n.SelectSingleNode('//dataBlock'), $true), $raiz.SelectSingleNode('dataBlock'))
    $viejo = $raiz.SelectSingleNode('program')   # una base sin programa: se coloca tras logicConf
    $ancla = if ($viejo) { $viejo } else { $raiz.SelectSingleNode('logicConf').NextSibling }
    foreach ($p in $n.SelectNodes('//program')) { [void]$raiz.InsertBefore($d.ImportNode($p, $true), $ancla) }
    if ($viejo) { [void]$raiz.RemoveChild($viejo) }
    $k = 0; foreach ($p in $raiz.SelectNodes('program/identProgram')) { $k++; $p.SetAttribute('SectionOrder', "$k") }
    $tarea = $raiz.SelectSingleNode("//taskDesc[@task='MAST']")
    foreach ($s in @($tarea.SelectNodes('sectionDesc'))) { [void]$tarea.RemoveChild($s) }
    $k = 0; foreach ($s in $secciones) { $k++; $q = $d.CreateElement('sectionDesc'); $q.SetAttribute('name', $s); $q.SetAttribute('SectionOrder', "$k"); [void]$tarea.AppendChild($q) }
    $e.Delete(); $w2 = New-Object IO.StreamWriter($zip.CreateEntry('unitpro.xef').Open(), (New-Object Text.UTF8Encoding $false))
    $w2.Write($d.OuterXml); $w2.Close()
  } finally { $zip.Dispose() }
  "${Salida}: $k secciones"
}