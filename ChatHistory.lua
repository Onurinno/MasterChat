local _, ns = ...
local L = ns.L

local ChatHistory = {}
ns:RegisterModule(ChatHistory)

-- Intent: Son konuşmaları saklamak. Oyun /reload'da ve yeniden girişte chat pencerelerini boş
-- başlatıyor. Oyundan çıkarken (PLAYER_LOGOUT, /reload'da da geliyor) her pencerenin son N
-- satırını karaktere özel kayda (MasterChatCharDB) yazıyoruz; girişte aynı pencereye geri
-- koyuyoruz. Geri konan satırların altına soluk bir "önceki oturum" çizgisi ekleniyor ki yeni
-- mesajlarla karışmasın. N ayarlardan seçiliyor: 0 (kapalı), 20, 50, 100, 150, 200.
--
-- Okuma: GetMessageInfo sadece okuyor. Midnight'ta savaş sırasında gelen mesajlar gizli değer
-- olabiliyor; onlar okunamadığı için kayda alınmıyor.
-- Yazma: Satırlar BackFillMessage ile pencerenin en eski ucuna ekleniyor. Bu fonksiyon Blizzard'ın
-- eklentilere açık, "eklenti kodundan çağrılsa bile güvenli çalışan" listesinde
-- (ScrollingMessageFrameSecureMixin). En eski uca eklendiği için girişte bizden önce gelmiş bir
-- mesaj olsa bile sıra bozulmuyor.
-- Combat Log penceresi (2) kayda alınmıyor; o pencere savaş kaydını kendi sisteminden dolduruyor.

ns.CHAT_HISTORY_CHOICES = { 0, 20, 50, 100, 150, 200 }

local COMBAT_LOG_ID = 2
-- Blizzard chat pencerelerine 128 satır sınırı koyuyor; 150 ve 200 seçenekleri sığsın diye sınır
-- gerektiğinde yükseltiliyor (yeni mesajlar için de pay bırakarak).
local MAX_LINES_MARGIN = 100

local function GetSeparatorText()
	return "|cff6f7787·  " .. L.HISTORY_SEPARATOR .. "  ·|r"
end

local function IsReadable(value)
	return not (issecretvalue and issecretvalue(value))
end

local function SaveWindow(frame, limit)
	local count = frame:GetNumMessages()
	if type(count) ~= "number" or not IsReadable(count) or count == 0 then
		return nil
	end
	local separator = GetSeparatorText()
	local lines = {}
	for index = count, 1, -1 do
		local text, r, g, b = frame:GetMessageInfo(index)
		if type(text) == "string" and IsReadable(text) and text ~= separator then
			-- Yeniden eskiye toplanıyor; en sonda ters çevrilip eskiden yeniye saklanıyor.
			table.insert(lines, {
				text = text,
				r = IsReadable(r) and r or 1,
				g = IsReadable(g) and g or 1,
				b = IsReadable(b) and b or 1,
			})
			if #lines >= limit then
				break
			end
		end
	end
	local ordered = {}
	for index = #lines, 1, -1 do
		table.insert(ordered, lines[index])
	end
	return ordered
end

local function SaveAll()
	-- Eklenti çakışma yüzünden kapalıysa (ns.active false) eski kayda dokunmuyoruz.
	if not (ns.active and ns.db and ns.charDB) then
		return
	end
	local limit = ns.db.chatHistoryLines
	local saved = {}
	if ns.active and type(limit) == "number" and limit > 0 then
		for windowID = 1, Constants.ChatFrameConstants.MaxChatWindows do
			local frame = _G["ChatFrame" .. windowID]
			if windowID ~= COMBAT_LOG_ID and frame and (frame.isDocked or frame:IsShown()) then
				local lines = SaveWindow(frame, limit)
				if lines and #lines > 0 then
					saved[windowID] = lines
				end
			end
		end
	end
	ns.charDB.chatHistory = saved
end

local restored = false

-- Satırlar en eski uca ekleniyor: önce ayırıcı çizgi, sonra kayıtlı satırlar yeniden eskiye.
-- Sonuçta pencerede sıra: eski satırlar, ayırıcı, bu oturumun mesajları.
local function RestoreAll()
	if restored then
		return
	end
	restored = true
	local limit = ns.db.chatHistoryLines
	if type(limit) ~= "number" or limit <= 0 then
		return
	end
	for windowID, lines in pairs(ns.charDB.chatHistory) do
		local frame = _G["ChatFrame" .. windowID]
		if frame and frame.BackFillMessage and type(lines) == "table" and #lines > 0 then
			if frame.GetMaxLines and frame.SetMaxLines and frame:GetMaxLines() < limit + MAX_LINES_MARGIN then
				frame:SetMaxLines(limit + MAX_LINES_MARGIN)
			end
			frame:BackFillMessage(GetSeparatorText(), 1, 1, 1)
			local first = math.max(1, #lines - limit + 1)
			for index = #lines, first, -1 do
				local line = lines[index]
				if type(line) == "table" and type(line.text) == "string" then
					frame:BackFillMessage(line.text, line.r or 1, line.g or 1, line.b or 1)
				end
			end
		end
	end
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGOUT")
watcher:SetScript("OnEvent", SaveAll)

function ChatHistory:Init()
	RestoreAll()
end

function ChatHistory:Apply() end
