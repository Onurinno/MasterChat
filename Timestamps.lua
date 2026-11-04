local _, ns = ...
local L = ns.L

local Timestamps = {}
ns:RegisterModule(Timestamps)

-- Intent: Saati mesajlara kendimiz eklemiyoruz; oyunun kendi "showTimestamps" ayarını
-- değiştiriyoruz. Blizzard bu ayarı her mesajda ChatFrameUtil.GetTimestampFormat ile okuyor.
-- Alternatif (mesajları AddMessage kancasıyla değiştirmek) Midnight'ta savaş içindeki gizli
-- mesajlarda hata verir ve diğer chat eklentileriyle çakışır.
--
-- "||" WoW metinlerinde tek bir "|" karakteri olarak görünür; "|cff9d9d9d ... |r" gri renk verir.
-- Böylece "styled" biçimi örnek ekran görüntüsündeki "01:41:37 |" görünümünü verir.
ns.TIMESTAMP_FORMATS = {
	{ key = "hm", format = "%H:%M " },
	{ key = "hms", format = "%H:%M:%S " },
	{ key = "hm12", format = "%I:%M %p " },
	{ key = "hms_styled", format = "|cff9d9d9d%H:%M:%S |||r ", styled = true },
}

local function FindFormat(key)
	for _, entry in ipairs(ns.TIMESTAMP_FORMATS) do
		if entry.key == key then
			return entry
		end
	end
	return ns.TIMESTAMP_FORMATS[#ns.TIMESTAMP_FORMATS]
end

function ns.GetTimestampLabel(entry)
	local label = TimeUtil.BetterDate(entry.format, time())
	if entry.styled then
		label = label .. " " .. L.FORMAT_SUFFIX_STYLED
	end
	return label
end

function Timestamps:Apply()
	local wanted = "none"
	if ns.db.showTimestamps then
		wanted = FindFormat(ns.db.timestampFormat).format
	end
	if C_CVar.GetCVar("showTimestamps") ~= wanted then
		C_CVar.SetCVar("showTimestamps", wanted)
	end
end
