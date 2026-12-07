-- Master ClearChat duman testlerinin ortak sahte oyun parçaları (tools/smoke.js her
-- senaryoda wowmock.lua'dan sonra, adım dosyasından önce yükler).
--
-- Intent: Buradaki sahte fonksiyonlar oyunun sadık kopyası değil; her birinin gerçek davranışı
-- Letters.lua'nın başlığında kaynağıyla yazılı. Sahte veri oyunun ayırdığı alanları ayrı
-- değerlerle verir (fısıltıda tam ad ile görünen ad, Battle.net'te ad kodu ile BattleTag) ki
-- karıştırılırsa test yakalasın. İki senaryo (aile yok / aile var) aynı parçaları kullanır.

---------------------------------------------------------------------------
-- Ek sahte oyun fonksiyonları
---------------------------------------------------------------------------

time = function() return 1700000000 + Mock.now end
issecretvalue = function(value) return type(value) == "table" and value.__secret == true end
local SECRET = { __secret = true }

-- Aynı sunucudaki oyuncunun adından sunucu atılır (oyunun "none" kipi).
Ambiguate = function(name) return (name:gsub("%-Deneme$", "")) end
ChatTypeInfo = { WHISPER = { r = 1, g = 0.5, b = 1 }, BN_WHISPER = { r = 0, g = 1, b = 0.96 } }
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 }, ROGUE = { r = 1, g = 0.96, b = 0.41 } }
Mock.classes = { ["Player-1-AYLA"] = "ROGUE", ["Player-1-KEDI"] = "MAGE" }
GetPlayerInfoByGUID = function(guid) return "Sınıf", Mock.classes[guid] end

Mock.cursorPos = { 0, 0 }
GetCursorPosition = function() return Mock.cursorPos[1], Mock.cursorPos[2] end
Mock.mouseDown = {}
IsMouseButtonDown = function(button) return Mock.mouseDown[button] or false end
function GameTooltip:IsOwned() return false end

UIParent:SetSize(1920, 1080)

-- Sohbet penceresi: sağ üst köşesi (440, 230). İmlecin üstünde olup olmadığını test söyler.
ChatFrame1 = CreateFrame("ScrollingMessageFrame", "ChatFrame1", UIParent)
ChatFrame1.GetRight = function() return 440 end
ChatFrame1.GetTop = function() return 230 end
ChatFrame1.IsMouseOver = function() return Mock.overChat == true end
DEFAULT_CHAT_FRAME = ChatFrame1
CHAT_FRAMES = { "ChatFrame1" }
-- Sekme şeridi: Genel sekmesinin sağ kenarı 90, alt kenarı 230 (pencerenin üstü). Seçili
-- pencereyi test değiştirir.
ChatFrame2 = CreateFrame("ScrollingMessageFrame", "ChatFrame2", UIParent)
ChatFrame1Tab = CreateFrame("Button", "ChatFrame1Tab", UIParent)
ChatFrame1Tab.GetRight = function() return Mock.tabRight or 90 end
ChatFrame1Tab.GetBottom = function() return 230 end
GeneralDockManager = CreateFrame("Frame", "GeneralDockManager", UIParent)
GENERAL_CHAT_DOCK = { DOCKED_CHAT_FRAMES = { ChatFrame1 } }
Mock.selectedChat = ChatFrame1
FCFDock_GetSelectedWindow = function() return Mock.selectedChat end
-- Oyunun sekme tıklaması: eklenti sonradan çalışan bir kanca takıyor.
Mock.tabClicks = 0
FCF_Tab_OnClick = function() Mock.tabClicks = Mock.tabClicks + 1 end

Mock.sent = {}
Mock.lockdown = false
C_ChatInfo = {
	SendChatMessage = function(text, chatType, language, target)
		Mock.sent[#Mock.sent + 1] = { "chat", text, chatType, target }
	end,
	InChatMessagingLockdown = function() return Mock.lockdown end,
	IsChatLineCensored = function(lineID) return lineID == 99 end,
	ReplaceIconAndGroupExpressions = function(text) return (text:gsub("{rt1}", "<yıldız>")) end,
}
-- Battle.net: oturum numarası 7, ad kodu "|Kq7|k", BattleTag "Kedi#1234".
Mock.bnet = {
	[7] = { bnetAccountID = 7, accountName = "|Kq7|k", battleTag = "Kedi#1234", gameAccountInfo = { playerGuid = "Player-1-KEDI" } },
}
Mock.friends = { { bnetAccountID = 3, accountName = "|Kq3|k", battleTag = "Baska#1", gameAccountInfo = {} } }
C_BattleNet = {
	GetAccountInfoByID = function(id) return Mock.bnet[id] end,
	GetFriendAccountInfo = function(index) return Mock.friends[index] end,
	SendWhisper = function(id, text) Mock.sent[#Mock.sent + 1] = { "bnet", text, id } end,
}
BNGetNumFriends = function() return #Mock.friends end

-- Oyunun geçici fısıltı penceresi. Eklenti bunu HİÇ çağırmamalı (Letters.lua başlığı, "Sekme
-- hali"): çağrılırsa kaydedilir ve test yakalar.
Mock.tabs = {}
Mock.dedicated = {}
local function Token(kind, target) return kind:lower() .. ";;" .. target:lower() end
FCF_OpenTemporaryWindow = function(kind, target, source, select)
	local frame = CreateFrame("ScrollingMessageFrame", nil, UIParent)
	frame.lines = {}
	frame.AddMessage = function(_, text) frame.lines[#frame.lines + 1] = text end
	Mock.tabs[#Mock.tabs + 1] = { kind = kind, target = target, source = source, select = select, frame = frame }
	Mock.dedicated[Token(kind, target)] = 1
	return frame
end
FCFManager_GetNumDedicatedFrames = function(kind, target) return Mock.dedicated[Token(kind, target)] or 0 end

-- Oyunun yazı kutusunu açan fonksiyonlar: eklenti bunları da çağırmamalı.
Mock.handed = {}
ChatFrameUtil = {
	SendTellWithMessage = function(name, text) Mock.handed[#Mock.handed + 1] = { "tell", name, text } end,
	SendBNetTell = function(token) Mock.handed[#Mock.handed + 1] = { "bntell", token } end,
	GetActiveWindow = function() return nil end,
}

