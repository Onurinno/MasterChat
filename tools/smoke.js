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

// 2. Eklenti sahte oyunda, iki senaryo. Sadece gereken dosyalar yüklenir (TOC sırasıyla); oyunun
// ayar paneli (Settings.lua) ve öbür modüller oyunun ayar ve sohbet şablonlarına dayandığı için
// burada yok.
//   a) Aile yok: fısıltı mektupları ve ayarların oyunun panelinde kalması (smoke.lua).
//   b) Aile var: Master Forever'ın GERÇEK ortak çekirdeği (kardeş depodaki MasterCore klasörü)
//      sahte bir aile eklentisinin içinde yüklenir; Master ClearChat'in sayfaları ortak ayar
//      penceresine girer (smoke-family.lua). Çekirdeğin sözleşmesi değişirse burada görülür.
const FILES = ["Locales.lua", "Core.lua", "Controller.lua", "Letters.lua", "FamilyLocales.lua", "Family.lua"];

// Çekirdeğin dosyaları, MasterCore.xml'deki sırayla.
// Intent: Yayından önce ailenin ESKİ sürümleriyle de denenebilsin (oyuncu Master ClearChat'i
// güncelleyip ailenin geri kalanını eski bırakabilir): MCC_CORE_DIR başka bir çekirdek
// klasörünü gösterir (ör. `git archive v0.8.0 MasterCore` ile çıkarılmış kopya).
const CORE_DIR = need(process.env.MCC_CORE_DIR || path.join(SIBLING, "MasterCore"), "Ortak çekirdek (MasterCore)");
const CORE_FILES = [...fs.readFileSync(path.join(CORE_DIR, "MasterCore.xml"), "utf8")
  .replace(/<!--[\s\S]*?-->/g, "")
  .matchAll(/<Script\s+file="([^"]+)"/g)].map((match) => match[1]);

function scenario(scripts, lists) {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  for (const [name, values] of Object.entries(lists)) {
    lua.lua_createtable(L, values.length, 0);
    values.forEach((value, index) => {
      lua.lua_pushstring(L, to_luastring(value));
      lua.lua_rawseti(L, -2, index + 1);
    });
    lua.lua_setglobal(L, to_luastring(name));
  }
  for (const [file, label] of scripts) {
    const source = fs.readFileSync(file, "utf8");
    let error = null;
    if (lauxlib.luaL_loadbuffer(L, to_luastring(source), null, to_luastring("@" + label)) !== lua.LUA_OK) {
      error = to_jsstring(lua.lua_tostring(L, -1));
    } else if (lua.lua_pcall(L, 0, 0, 0) !== lua.LUA_OK) {
      error = to_jsstring(lua.lua_tostring(L, -1));
    }
    if (error) {
      console.error("DUMAN TESTİ BAŞARISIZ: " + error);
      process.exit(1);
    }
  }
}

const addon = {
  ADDON_FILES: FILES,
  ADDON_SOURCES: FILES.map((file) => fs.readFileSync(path.join(ROOT, file), "utf8")),
};
const here = (name) => [path.join(__dirname, name), name];

console.log("-- aile yok");
scenario([[MOCK, "wowmock.lua"], here("smoke-mocks.lua"), here("smoke.lua")], addon);
console.log("-- aile var (gerçek ortak çekirdek)");
// Çekirdeğin kendi testlerinde kullandığı ek sahte oyun parçaları (mini harita, sınıf, çanta...):
// çekirdeğin giriş işleri onlara dayanıyor.
const CORE_MOCK_DIR = need(path.join(SIBLING, "tools", "smoke", "mocks"), "Çekirdeğin sahte oyun parçaları");
const coreMocks = fs.readdirSync(CORE_MOCK_DIR).filter((file) => file.endsWith(".lua")).sort()
  .map((file) => [path.join(CORE_MOCK_DIR, file), "mocks/" + file]);
scenario([[MOCK, "wowmock.lua"], ...coreMocks, here("smoke-mocks.lua"), here("smoke-family.lua")], {
  ...addon,
  CORE_FILES,
  CORE_SOURCES: CORE_FILES.map((file) => fs.readFileSync(path.join(CORE_DIR, file.split("\\").join(path.sep)), "utf8")),
});
// Ailenin ortak penceresi olmayan eski bir sürümü kuruluyken ayarlar oyunun panelinde kalmalı.
console.log("-- aile var ama eski (ortak pencere yok)");
scenario([[MOCK, "wowmock.lua"], here("smoke-mocks.lua"), here("smoke-oldcore.lua")], addon);
console.log("DUMAN TESTİ GEÇTİ");
