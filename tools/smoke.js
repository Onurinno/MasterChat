// Master ClearChat duman testi. Kullanım: node tools/smoke.js
//
// Intent: Oyunu buradan çalıştıramıyoruz. Fısıltı mektuplarının (Letters.lua) mantığı (konuşma
// anahtarı, tık ile sürüklemenin ayrılması, sekmeye çevirme, kayıt, düzenleme kipi kaydı) oyuna
// girmeden çalıştırılıp sınanıyor: yanlış yazılmış değişken ve nil çağrısı burada yakalanır.
// Oyunun gerçek davranışını kanıtlamaz; oyun içi deneme yine gerekir.
// Düzenek kardeş depodan (Master Controller, aynı yazar): Lua motoru fengari ve sahte oyun
// ortamı tools/smoke/wowmock.lua. O depo bu deponun yanında (../MasterController) durmalı;
// yoksa test çalışmaz ve bunu söyler. Bu betik oyuncuya giden zip'e girmez (.pkgmeta: tools).
"use strict";
const fs = require("fs");
const path = require("path");

const ROOT = path.join(__dirname, "..");
const SIBLING = path.join(ROOT, "..", "MasterController");

function need(file, what) {
  if (!fs.existsSync(file)) {
    console.error(what + " bulunamadı: " + file);
    console.error("Master Controller deposu bu deponun yanında (../MasterController) olmalı ve orada npm install çalıştırılmış olmalı.");
    process.exit(2);
  }
  return file;
}

const fengari = require(need(path.join(SIBLING, "node_modules", "fengari"), "fengari"));
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = fengari;
const MOCK = need(path.join(SIBLING, "tools", "smoke", "wowmock.lua"), "Sahte oyun ortamı");

// 1. Yazım: bütün Lua dosyaları oyunun Lua 5.1'iyle okunabiliyor mu (fengari 5.3 çalıştırır,
// 5.1'de olmayan yazımı fark etmez).
const luaparsePath = path.join(SIBLING, "node_modules", "luaparse");
if (fs.existsSync(luaparsePath)) {
  const luaparse = require(luaparsePath);
  for (const name of fs.readdirSync(ROOT).filter((file) => file.endsWith(".lua")).sort()) {
    try {
      luaparse.parse(fs.readFileSync(path.join(ROOT, name), "utf8"), { luaVersion: "5.1" });
    } catch (err) {
      console.error("YAZIM HATASI " + name + ": " + err.message);
      process.exit(1);
    }
  }
}

// 2. Mektup modülü sahte oyunda. Sadece gereken dosyalar yüklenir (TOC sırasıyla); ayar paneli
// ve öbür modüller oyunun ayar ve sohbet şablonlarına dayandığı için burada yok.
const FILES = ["Locales.lua", "Core.lua", "Controller.lua", "Letters.lua"];

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);

function pushList(name, values) {
  lua.lua_createtable(L, values.length, 0);
  values.forEach((value, index) => {
    lua.lua_pushstring(L, to_luastring(value));
    lua.lua_rawseti(L, -2, index + 1);
  });
  lua.lua_setglobal(L, to_luastring(name));
}

function run(file, label) {
  const source = fs.readFileSync(file, "utf8");
  if (lauxlib.luaL_loadbuffer(L, to_luastring(source), null, to_luastring("@" + label)) !== lua.LUA_OK) {
    return to_jsstring(lua.lua_tostring(L, -1));
  }
  if (lua.lua_pcall(L, 0, 0, 0) !== lua.LUA_OK) {
    return to_jsstring(lua.lua_tostring(L, -1));
  }
  return null;
}

pushList("ADDON_FILES", FILES);
pushList("ADDON_SOURCES", FILES.map((file) => fs.readFileSync(path.join(ROOT, file), "utf8")));
for (const [file, label] of [[MOCK, "wowmock.lua"], [path.join(__dirname, "smoke.lua"), "smoke.lua"]]) {
  const error = run(file, label);
  if (error) {
    console.error("DUMAN TESTİ BAŞARISIZ: " + error);
    process.exit(1);
  }
}
console.log("DUMAN TESTİ GEÇTİ");
