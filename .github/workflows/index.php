<?php
// PAW EA ROBOT V2 - Demo dashboard.
// UI only: no trade execution and no claim of MT5 connection.
?><!doctype html>
<html lang="id">
<head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="theme-color" content="#b87508"><title>PAW EA ROBOT | Demo Dashboard</title>
<style>
:root{--gold:#bd790b;--ink:#242424;--muted:#777;--bg:#f4f4f4;--white:#fff;--green:#16804a;--red:#bd3434}
*{box-sizing:border-box}body{margin:0;background:var(--bg);font-family:Arial,Helvetica,sans-serif;color:var(--ink)}
.hero{background:linear-gradient(135deg,#d18712,#a96300);color:#fff;text-align:center;padding:38px 18px 42px;border-radius:0 0 42px 42px}
.robot{font-size:62px;line-height:1.2}.welcome{font-size:19px;margin:4px}.hero h1{font-size:36px;margin:16px 0}.sub{font-size:18px;letter-spacing:.4px}
.wrap{max-width:900px;margin:0 auto;padding:28px 18px 48px}.actions{display:grid;grid-template-columns:repeat(3,1fr);gap:14px;margin:22px 0 40px}
.action{background:#fff;border:0;border-radius:20px;padding:20px 8px;box-shadow:0 5px 18px #0000000b;font-size:18px;font-weight:bold;color:#333;cursor:pointer}
.action span{display:block;font-size:38px;margin-bottom:8px}.section{font-size:19px;color:#777;font-weight:bold;margin:28px 0 16px}
.robot-card,.panel{background:#fff;border-radius:22px;padding:22px;box-shadow:0 5px 20px #0000000a;margin-bottom:16px}
.robot-row{display:flex;align-items:center;gap:18px}.robot-icon{font-size:48px}.robot-name{font-size:23px;font-weight:bold}.status{color:var(--red);font-weight:bold;margin-top:5px}
.add{width:100%;background:var(--gold);border:0;color:white;border-radius:20px;padding:22px 12px;font-size:23px;font-weight:bold;cursor:pointer;margin:2px 0 18px}.add small{display:block;font-size:17px;font-weight:normal;margin-top:8px}
.panel h2{font-size:25px;margin:8px 0 28px}.field{width:100%;padding:17px;border:1px solid #ddd;border-radius:14px;font-size:17px;margin:8px 0 14px}
.primary{width:100%;background:var(--gold);border:0;color:white;border-radius:14px;padding:17px;font-size:18px;font-weight:bold;cursor:pointer}
.note{font-size:13px;color:#777;line-height:1.55;margin-top:14px}.grid{display:grid;grid-template-columns:repeat(2,1fr);gap:12px}.stat{background:#fafafa;border:1px solid #eee;border-radius:14px;padding:15px}.stat b{display:block;font-size:13px;color:#777;margin-bottom:7px}.stat strong{font-size:17px}
button:focus,input:focus{outline:3px solid #e9c27f;outline-offset:2px}
@media(max-width:520px){.wrap{padding:22px 15px}.actions{gap:9px}.action{font-size:15px;padding:17px 4px}.action span{font-size:32px}.robot-name{font-size:19px}.hero h1{font-size:31px}.sub{font-size:15px}.grid{grid-template-columns:1fr}}
</style></head>
<body>
<header class="hero"><div class="robot">🤖</div><div class="welcome">WELCOME TO</div><h1>PAW EA ROBOT</h1><div class="sub">SCALPER M1 PRO · DEMO DASHBOARD</div></header>
<main class="wrap">
<div class="actions">
<button class="action" id="stopBtn"><span>⏹️</span>STOP</button>
<button class="action" id="symbolsBtn"><span>⚙️</span>SYMBOLS</button>
<button class="action" id="deleteBtn"><span>🗑️</span>DELETE</button>
</div>
<div class="section">ROBOTS LIST</div>
<div id="robots"><div class="robot-card robot-row" data-robot="PAW SCALPER M1 PRO"><div class="robot-icon">🤖</div><div><div class="robot-name">PAW SCALPER M1 PRO</div><div class="status" id="robotStatus">BELUM AKTIVASI</div></div></div></div>
<button class="add" id="addBtn">＋ ADD A NEW ROBOT<small>Enter your license key</small></button>
<section class="panel" id="activation"><h2>Aktivasi Robot</h2>
<form id="licenseForm"><input class="field" id="licenseKey" placeholder="PAW-XXXXXXXXXXXXXXXXXXXX" maxlength="64" autocomplete="off" aria-label="License key"><button class="primary" type="submit">AKTIVASI LICENSE</button></form>
<p class="note" id="licenseMsg">DEMO ONLY · Sistem lisensi belum dihubungkan ke server. Aktivasi tidak akan dianggap berhasil sebelum backend lisensi dipasang.</p></section>
<section class="panel"><h2>Status Koneksi</h2><div class="grid">
<div class="stat"><b>WEBSITE</b><strong style="color:var(--green)">ONLINE</strong></div>
<div class="stat"><b>MT5 BRIDGE</b><strong style="color:var(--red)">BELUM TERHUBUNG</strong></div>
<div class="stat"><b>MODE</b><strong>DEMO ONLY</strong></div>
<div class="stat"><b>TRADING</b><strong>NONAKTIF</strong></div>
</div><p class="note">Website ini belum mengirim perintah trading. EA harus berjalan di MT5 pada VPS Windows dan membutuhkan API bridge yang dikonfigurasi secara aman.</p></section>
</main>
<script>
document.getElementById('stopBtn').addEventListener('click',()=>alert('Dashboard masih mode tampilan. Perintah STOP belum dikirim ke EA karena API bridge belum dipasang.'));
document.getElementById('symbolsBtn').addEventListener('click',()=>alert('Daftar simbol demo: XAUUSD, EURUSD, GBPUSD. Pengaturan live belum tersedia.'));
document.getElementById('deleteBtn').addEventListener('click',()=>{if(confirm('Hapus robot contoh dari tampilan lokal?'))document.getElementById('robots').innerHTML='<div class="robot-card">Belum ada robot. Tekan ADD A NEW ROBOT untuk menambahkan.</div>';});
document.getElementById('addBtn').addEventListener('click',()=>{document.getElementById('licenseKey').focus();document.getElementById('activation').scrollIntoView({behavior:'smooth'});});
document.getElementById('licenseForm').addEventListener('submit',e=>{e.preventDefault();const key=document.getElementById('licenseKey').value.trim();const msg=document.getElementById('licenseMsg');msg.textContent=key?'Belum dapat diverifikasi: server lisensi belum dikonfigurasi.':'Masukkan license key terlebih dahulu.';});
</script></body></html>