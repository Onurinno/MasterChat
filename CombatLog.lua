local _, ns = ...
local L = ns.L

local CombatLog = {}
ns:RegisterModule(CombatLog)

-- Intent: Combat Log sekmesini kapatmak yerine küçültüp tıklanamaz yapıyoruz. Blizzard Combat
-- Log penceresinin (ChatFrame2) kapatılmasını desteklemiyor; kapatmaya zorlamak pencere düzenini
-- kaydeden kodla çakışır ve geri açmak zorlaşır. Küçültme yönteminde kayıt arka planda sürer,
-- ayar kapatılınca sekme olduğu gibi geri gelir. Güncel EnhanceQoL eklentisi de aynı yolu
-- kullanıyor. Yan sekmeler soldaki sekmenin sağ kenarına bağlı olduğu için küçülen sekmenin yeri
-- kendiliğinden kapanıyor, Blizzard'ın sekme dizilimini yeniden çalıştırmaya gerek kalmıyor.
local HIDDEN_SCALE = 0.01

local isHidden = false
local warnedUndocked = false

local function IsCombatLogSelected()
	return FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK) == ChatFrame2
end

local function HideTab()
	if isHidden then
		return
	end
	if not ChatFrame2.isDocked then
		if not warnedUndocked then
			ns.Print(L.COMBAT_LOG_UNDOCKED)
			warnedUndocked = true
		end
		return
	end
	-- Intent: Combat Log o an seçiliyse sekmesini gizlemek kullanıcıyı çıkışı olmayan bir
	-- pencerede bırakır. Sekmeyi bizim kodumuzla değiştirmek yerine (bu, chat yazma kutusunun
	-- kullandığı seçim bilgisini kirletebilirdi) kullanıcı başka sekmeye geçene kadar bekliyoruz.
	-- FCFDock_SelectWindow kancası o anda Apply'ı yeniden çalıştırıyor.
	if IsCombatLogSelected() then
		return
	end
	ChatFrame2Tab:EnableMouse(false)
	ChatFrame2Tab:SetScale(HIDDEN_SCALE)
	isHidden = true
	-- Küçültülen sekme tamamen görünmez de olsun (Tabs.lua, GetForcedTabAlpha).
	ns.RefreshTabAlpha(ChatFrame2)
end

local function ShowTab()
	if not isHidden then
		return
	end
	ChatFrame2Tab:SetScale(1)
	ChatFrame2Tab:EnableMouse(true)
	isHidden = false
	ns.RefreshTabAlpha(ChatFrame2)
end

function ns.IsCombatLogTabHidden()
	return isHidden
end

function CombatLog:Init()
	hooksecurefunc("FCFDock_SelectWindow", function()
		if ns.active and ns.db.hideCombatLog and not isHidden then
			HideTab()
		end
	end)
end

function CombatLog:Apply()
	if not (ChatFrame2 and ChatFrame2Tab) then
		return
	end
	if ns.db.hideCombatLog then
		HideTab()
	else
		ShowTab()
	end
end
