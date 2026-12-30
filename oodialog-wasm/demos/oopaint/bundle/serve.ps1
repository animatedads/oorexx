# serve.ps1: serves ooPaint's web folder on this computer only and opens it in the browser (Windows).
# Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
# Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  Licence: CPL 1.0 (file LICENSE).
#
# Windows PowerShell 5.1 (in every Windows 10 and 11) or PowerShell 7; nothing to install.
# ooRexx/WASM uses threads (SharedArrayBuffer), which a browser gives only to a page sent with
# the cross-origin isolation headers below; a page opened as a file does not work.
# Listens on localhost only. Run it through start-windows.bat.
param([switch]$NoBrowser)
$ErrorActionPreference = 'Stop'
$web = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot 'web'))
$types = @{
  '.html' = 'text/html; charset=utf-8'; '.js' = 'text/javascript; charset=utf-8';
  '.mjs' = 'text/javascript; charset=utf-8'; '.wasm' = 'application/wasm';
  '.data' = 'application/octet-stream'; '.rex' = 'text/plain; charset=utf-8';
  '.cls' = 'text/plain; charset=utf-8'; '.txt' = 'text/plain; charset=utf-8';
  '.bmp' = 'image/bmp'; '.png' = 'image/png'; '.ico' = 'image/x-icon'; '.css' = 'text/css; charset=utf-8'
}

$listener = $null
foreach ($port in 8765..8864) {
  $try = New-Object System.Net.HttpListener
  $try.Prefixes.Add("http://localhost:$port/")
  try { $try.Start(); $listener = $try; break } catch { $try.Close() }
}
if ($listener -eq $null) { Write-Host 'serve.ps1: no free port between 8765 and 8864'; exit 1 }
$url = "http://localhost:$port/"
Write-Host "ooPaint is at $url"
Write-Host 'Leave this window open while you paint. Close it, or press Ctrl+C, to stop.'
if (-not $NoBrowser) { Start-Process $url }

try {
  while ($listener.IsListening) {
    $ctx = $listener.GetContext()
    $res = $ctx.Response
    try {
      $res.AddHeader('Cross-Origin-Opener-Policy', 'same-origin')
      $res.AddHeader('Cross-Origin-Embedder-Policy', 'require-corp')
      $res.AddHeader('Cross-Origin-Resource-Policy', 'same-origin')
      $res.AddHeader('Cache-Control', 'no-cache')
      $rel = [System.Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath).TrimStart('/')
      if ($rel -eq '') { $rel = 'index.html' }
      $file = [System.IO.Path]::GetFullPath((Join-Path $web $rel))
      if (-not $file.StartsWith($web + [System.IO.Path]::DirectorySeparatorChar) -or -not (Test-Path -LiteralPath $file -PathType Leaf)) {
        $res.StatusCode = 404
        $body = [System.Text.Encoding]::UTF8.GetBytes('not found')
      } else {
        $ext = [System.IO.Path]::GetExtension($file).ToLower()
        if ($types.ContainsKey($ext)) { $res.ContentType = $types[$ext] } else { $res.ContentType = 'application/octet-stream' }
        $body = [System.IO.File]::ReadAllBytes($file)
      }
      $res.ContentLength64 = $body.Length
      if ($ctx.Request.HttpMethod -ne 'HEAD') { $res.OutputStream.Write($body, 0, $body.Length) }
    } catch {
      # the browser gave up on a request: carry on with the next one
    } finally {
      try { $res.Close() } catch { }
    }
  }
} finally {
  $listener.Stop()
}
