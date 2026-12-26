require "Callback"
require "Character"
require "Logging"
require "Navigation"
require "UINav"
require "Utils"

function IsFishingAvailable()
  return IPC.IsInstalled("AutoHook") and IPC.IsInstalled("TextAdvance")
end

function IsGathering()
  return GetCharacterCondition(6)
end

function IsFishingWaiting()
  return GetCharacterCondition(43) and not GetCharacterCondition(42)
end

function IsInCutScene()
  return GetCharacterCondition(35)
end

function IsFisher()
  return GetClassJobId() == 18
end

function GetTimeToNextBoat(offset)
  offset = offset or 0
  local interval = 2 * 60 * 60
  local dt = os.date("!*t")
  local hour = tonumber(dt.hour)
  local min = tonumber(dt.min)
  local sec = tonumber(dt.sec)
  if not hour or not min or not sec then return nil end
  local time_past = 60 * (60 * math.fmod(hour, 2) + min) + sec + offset
  return interval - math.fmod(time_past, interval)
end

function GoToOceanFishing()
  if not IsInLimsa() or not GetDistanceToObject("Dryskthota") then
    TeleportToLimsa()
    yield("/li Arcanists")
    yield("/wait 3")
    WaitWhile(function () return LifestreamIsBusy() or not IsPlayerAvailable() end)
  end
  return NavToObject("Dryskthota", 3, false, 30)
end

function EquipBait(bait)
  if bait then
    repeat yield("/sbait "..GetItemName(bait)) until WaitUntil(function () return GetCurrentBait() == bait end, 1)
  end
end

function BuyOceanFishingBaitAndRepair()
  local oceanBuyBait = {
    [0] = 29714,
    [1] = 29715,
    [2] = 29716,
  }

  if not NavToObject("Merchant & Mender", 3, false, 10) then return end

  if not InteractWith("Merchant & Mender", "SelectIconString") then return end
  Callback("SelectIconString", true, 0)
  if AwaitAddonReady("Shop", 3) then
    for i, id in pairs(oceanBuyBait) do
      while GetItemCount(id) < 200 do
        local last_count = GetItemCount(id)
        Callback("Shop", true, 0, i, 99)
        Callback("Shop", true, 7, i)
        if AwaitAddonReady("SelectYesno", 1) then
          Callback("SelectYesno", true, 0)
          AwaitAddonGone("SelectYesno", 1)
          WaitWhile(function () return GetItemCount(id) == last_count end, 1)
        end
      end
    end
    Callback("Shop", true, -1)
    AwaitAddonGone("Shop", 1)
  end
  WaitForNavReady()

  if not InteractWith("Merchant & Mender", "SelectIconString") then return end
  Callback("SelectIconString", true, 1)
  if AwaitAddonReady("Repair", 3) then
    Callback("Repair", true, 0)
    if AwaitAddonReady("SelectYesno", 2) then
      Callback("SelectYesno", true, 0)
      AwaitAddonGone("SelectYesno", 1)
    end
    Callback("Repair", true, -1)
    AwaitAddonGone("Repair", 1)
  end
  WaitForNavReady()
end

function DoOceanFishing()
  local oceanMapBait = {
    ["Galadion Bay"] = 29716,
    ["Rhotano Sea"] = 29716,
    ["The Cieldalaes"] = 29714,
    ["The Bloodbrine Sea"] = 29715,
    ["Rothlyt Sound"] = 29716,
    ["The Northern Strait of Merlthor"] = 29714,
    ["The Southern Strait of Merlthor"] = 29715,
  }

  WaitForNavReady()
  if not NavToPoint(7.5, 6.7, -6.0, 0.3, false, 30, false) and not IsGathering() then return end
  EquipBait(oceanMapBait[GetNewNodeText("IKDFishingLog", 1, 6)])
  SetAutoHookState(true)
  if not RepeatUntil(function () yield("/ac cast") end, IsFishingWaiting, 30, 0.5) then return end
  WaitWhile(IsGathering, 420, 1)
  SetAutoHookState(false)
end

function GetFishingZoneTimeLeft()
  if not IsAddonReady("IKDFishingLog") then return 0 end
  local time_text = GetNewNodeText("IKDFishingLog", 1, 8)
  if StringIsEmpty(time_text) then return 0 end
  local minute, second = StringSplit(time_text, ":")
  if not minute or not second then return 0 end
  minute, second = tonumber(minute) or 0, tonumber(second) or 0
  return minute * 60 + second
end

function DoOceanFishingRoute()
  local function isBetweenFishingZones()
    if IsAddonReady("IKDResult") then return false end
    if IsInCutScene() or not IsPlayerAvailable() or not IsAddonReady("IKDFishingLog") then
      return true
    end
    if GetFishingZoneTimeLeft() < 40 then return true end
    return false
  end

  SetAutoHookState(false)
  WaitForReadyInZone(900, 200, 1)
  while true do
    if not WaitWhile(isBetweenFishingZones, 100, 1) then return end
    if IsAddonReady("IKDResult") then
      repeat Callback("IKDResult", true, -1) until AwaitAddonGone("IKDResult", 1)
      WaitWhile(function () return IsInCutScene() or not IsPlayerAvailable() end, 60)
      WaitForNavReady()
      return
    end
    DoOceanFishing()
  end
end

function IsTimeToGoFish(offset, pre_time, end_buffer)
  pre_time = pre_time or 0
  local post_time = pre_time + 120*60
  end_buffer = end_buffer or 0
  local time = GetTimeToNextBoat(offset)
  if pre_time > 0 and time < pre_time then
    return true
  elseif pre_time < 0 and time > 120 * 60 + pre_time then
    return false
  elseif time > 105 * 60 + end_buffer then
    return true
  end
  return false
end

function GoDoOceanFishing(food, offset)
  if not IsFisher() then return end
  EquipRecommendedGear()

  yield("/at y")
  if not GoToOceanFishing() then return end
  BuyOceanFishingBaitAndRepair()

  if not NavToObject("Dryskthota", 3, false, 10) then return end
  WaitUntil(function () local time = GetTimeToNextBoat(offset) return time > 105 * 60 + 5 and time < 120 * 60 - 5 end)

  if food then
    UseItem(food)
    UseItem(food)
  end

  if not InteractWith("Dryskthota", "SelectString") then return end
  RepeatUntil(
    function () CallbackTimeout(1, "SelectString", true, 0) end,
    function () return AwaitAddonReady("SelectYesno", 1) end,
    30
  )
  repeat
    Callback("SelectYesno", true, 0)
  until AwaitAddonGone("SelectYesno", 1)

  yield("/pnotify s 16")
  if not AwaitAddonReady("ContentsFinderConfirm", 16 * 60) then return end
  Callback("ContentsFinderConfirm", true, 8)
  yield("/pnotify r")

  DoOceanFishingRoute()
end

function RetainerOceanFishingLoop(food, offset, pre_time, end_buf)
  if not IsFishingAvailable() then Logging.Error("fishing not available") return end

  food = food or 4673
  offset = offset or 0
  pre_time = pre_time or 300
  end_buf = end_buf or 150

  while true do
    if IsTimeToGoFish(offset, pre_time, end_buf) then
      local fisher = ARFindFishCharacterToLevel()
      if fisher then
        ARRelogTo(fisher)
        GoDoOceanFishing(food, offset)
        ReturnToBell()
        ARItemSell()
        Logout()
      end
    end
    yield("/wait 60")
  end
end

