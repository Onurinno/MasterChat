local _, ns = ...
local L = ns.L

local HideChat = {}
ns:RegisterModule(HideChat)

-- Intent: Chat'i tek tuşla gizleyip geri getiren buton. Chat açıkken buton sağ alttaki köşe
-- butonlarının en altında duruyor; basınca chat gizleniyor ve buton ekranın sol alt köşesine
-- yerleşiyor. Tekrar basınca chat geri geliyor ve buton yerine dönüyor. Durum kayıtta tutuluyor;
-- /reload sonrası chat gizli kaldıysa gizli açılıyor.
--
-- Nasıl gizleniyor: Chat pencerelerini Hide() ile kapatmıyoruz. Blizzard bir pencere kapanınca
-- onu sunucuya "kapalı" diye kaydediyor (SetChatWindowShown) ve geri açmak pencere ayarlarını
-- bozabiliyor; ayrıca WoW Forever'ın kumanda katmanı pencere kapanınca devreye giriyor. Bunun
-- yerine pencereler, sekme şeridi ve sekmeler tamamen saydam yapılıyor ve fareyi yakalamaları
-- kapatılıyor; altlarındaki oyun dünyasına tıklanabiliyor. Gelen mesajlar arka planda birikmeye
-- devam ediyor, chat geri gelince hepsi orada.
-- Enter'a basıp yazmaya başlarsan sadece yazı kutusu görünüyor (SetIgnoreParentAlpha).

local BUTTON_SIZE = 20
local ICON_SIZE = 16
local CORNER_OFFSET = 6
local IDLE_ALPHA = 0.55
local EYE_TEXTURE = ns.MEDIA_PATH .. "IconEye"
local EYE_OFF_TEXTURE = ns.MEDIA_PATH .. "IconEyeOff"

local button
local mouseState = {}
local wheelState = {}
local appliedHidden = false

function ns.IsChatHidden()
	return ns.active and ns.db and ns.db.chatHidden == true
end

function ns.ToggleChatHidden()
	ns:Set("chatHidden", not ns.db.chatHidden)
end

-- Gizlenecek pencereler: tüm chat pencereleri ve sekmeleri (şeride bağlı olmayan, serbest
-- duran pencerelerin sekmeleri de).
local function ForEachChatPart(callback)
	ns.ForEachChatFrame(function(frame)
		callback(frame)
		local tab = _G[frame:GetName() .. "Tab"]
		if tab then
			callback(tab)
		end
	end)
end

local function DisableMouse(region)
	if mouseState[region] == nil then
		mouseState[region] = region:IsMouseEnabled()
		if region.IsMouseWheelEnabled then
			wheelState[region] = region:IsMouseWheelEnabled()
		end
	end
	region:EnableMouse(false)
	if region.EnableMouseWheel then
		region:EnableMouseWheel(false)
	end
end

local function RestoreMouse(region)
	if mouseState[region] ~= nil then
		region:EnableMouse(mouseState[region])
		mouseState[region] = nil
	end
	if wheelState[region] ~= nil then
		region:EnableMouseWheel(wheelState[region])
		wheelState[region] = nil
	end
end

-- Yazı kutusu chat penceresinin içinde; chat saydamken yazarken kutu görünsün diye sadece
-- odaktayken pencerenin saydamlığını yok sayıyor.
local hookedEditBoxes = {}

local function OnEditFocusGained(editBox)
	if ns.IsChatHidden() then
		editBox:SetIgnoreParentAlpha(true)
	end
end

local function OnEditFocusLost(editBox)
	editBox:SetIgnoreParentAlpha(false)
end

local function HookEditBoxes()
	ns.ForEachChatFrame(function(frame)
		local editBox = frame.editBox
		if editBox and not hookedEditBoxes[editBox] and editBox.SetIgnoreParentAlpha then
			hookedEditBoxes[editBox] = true
			editBox:HookScript("OnEditFocusGained", OnEditFocusGained)
			editBox:HookScript("OnEditFocusLost", OnEditFocusLost)
		end
	end)
end

local function ApplyChatVisibility(hidden)
	ForEachChatPart(function(region)
		if hidden then
			DisableMouse(region)
			-- Sekmelerin saydamlığı Tabs.lua'da (GetForcedTabAlpha) ayarlanıyor; pencerelerinki burada.
			if region.AddMessage then
				region:SetAlpha(0)
			end
		else
			RestoreMouse(region)
			if region.AddMessage then
				region:SetAlpha(1)
			end
		end
	end)
	GeneralDockManager:SetAlpha(hidden and 0 or 1)
	ns.ForEachChatFrame(function(frame)
		ns.RefreshTabAlpha(frame)
	end)
	appliedHidden = hidden
end

-- Buton
local function UpdateButtonLook()
	local hidden = ns.IsChatHidden()
	button.icon:SetTexture(hidden and EYE_TEXTURE or EYE_OFF_TEXTURE)
end

local function OnEnter(self)
	self:SetAlpha(1)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetText(ns.IsChatHidden() and L.SHOW_CHAT or L.HIDE_CHAT)
	GameTooltip:Show()
end

local function OnLeave(self)
	if self:GetParent() == UIParent then
		self:SetAlpha(IDLE_ALPHA)
	end
	GameTooltip:Hide()
end

local function CreateButton()
	button = CreateFrame("Button", "ClearChatHideButton", UIParent)
	button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
	button:SetFrameStrata("MEDIUM")
	button.icon = button:CreateTexture(nil, "OVERLAY")
	button.icon:SetSize(ICON_SIZE, ICON_SIZE)
	button.icon:SetPoint("CENTER")
	button:SetScript("OnMouseDown", function(self)
		self.icon:SetPoint("CENTER", 0, -1)
	end)
	button:SetScript("OnMouseUp", function(self)
		self.icon:SetPoint("CENTER", 0, 0)
	end)
	button:SetScript("OnClick", function()
		GameTooltip:Hide()
		ns.ToggleChatHidden()
	end)
	button:SetScript("OnEnter", OnEnter)
	button:SetScript("OnLeave", OnLeave)
	button:Hide()
	-- Buttons.lua köşe dizisine koyarken bu butonu buradan buluyor.
	ns.hideChatButton = button
end

-- Chat açık ve köşe butonları dizisi açıksa buton o dizide (Buttons.lua yerleştiriyor). Chat
-- gizliyken ya da dizi kapalıyken ekranın sol alt köşesinde, biraz soluk duruyor.
function ns.IsHideButtonStacked()
	return ns.db.hideChatButton and ns.db.compactButtons and not ns.IsChatHidden()
end

local function PlaceButton()
	if not ns.db.hideChatButton then
		button:Hide()
		return
	end
	UpdateButtonLook()
	if ns.IsHideButtonStacked() then
		button:SetAlpha(1)
		button:Show()
		return
	end
	if button:GetParent() ~= UIParent then
		button:SetParent(UIParent)
	end
	button:SetFrameStrata("MEDIUM")
	button:ClearAllPoints()
	button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", CORNER_OFFSET, CORNER_OFFSET)
	button:SetAlpha(button:IsMouseOver() and 1 or IDLE_ALPHA)
	button:Show()
end

function HideChat:Init()
	-- Buttons.lua'nın Apply'ı bundan sonra çalışıyor ve butonu köşe dizisine koyabiliyor.
	CreateButton()
end

function HideChat:Apply()
	HookEditBoxes()
	local hidden = ns.IsChatHidden()
	-- Yeni açılan fısıltı pencereleri de gizlensin diye gizliyken her seferinde baştan uygulanıyor;
	-- açıkken sadece gizliden açığa geçişte geri alınıyor.
	if hidden or appliedHidden then
		ApplyChatVisibility(hidden)
	end
	PlaceButton()
end
