--[[
    IY PANEL  -  bảng điều khiển bằng nút cho Infinite Yield

    - Không sửa file IY gốc. Script này dựng một bảng (tab, nút bật/tắt, thanh trượt,
      danh sách chọn người chơi, duyệt toàn bộ lệnh) rồi gọi lệnh của IY thay bạn.
    - Nếu IY chưa chạy, script tự tải IY chính chủ từ GitHub: EdgeIY/infiniteyield.
      Đây là kết nối mạng duy nhất của script này.
    - Mở/ẩn bảng: nút "Menu" (kéo được, dùng cho điện thoại) hoặc phím RightShift.
    - Mỗi trang có thanh cuộn to ở bên phải: nút ^ và v (giữ để cuộn liên tục), thanh kéo
      lớn (kéo bằng ngón tay), chạm vào rãnh để nhảy một trang.
    - Tab "Tất cả lệnh": toàn bộ lệnh của IY chia theo nhóm. Lệnh không có tham số thì
      bấm là chạy; lệnh có tham số mở form, ô người chơi được điền sẵn từ người bạn đã chọn.
    - Tùy chọn, đặt TRƯỚC khi chạy file này, ví dụ:
          getgenv().IYPanelConfig = { ascii = true, scale = 0.9, toggleKey = "RightControl" }
        ascii      = true   bỏ dấu tiếng Việt nếu font trong game hiển thị lỗi
        autoLoadIY = false  không tự tải IY (bạn tự chạy IY trước)
        scale      = số     cỡ bảng, mặc định 1
        toggleKey  = tên phím trong Enum.KeyCode
        maxResults = số     số lệnh hiện mỗi lần trong tab "Tất cả lệnh", mặc định 100
    - Các lệnh nhắm vào người chơi khác để làm phiền hoặc gây hại (fling, bang,
      loopbring, hitbox...) không được đưa lên bảng. IY vẫn nguyên vẹn, bạn vẫn gõ
      được chúng trong thanh lệnh của IY nếu muốn.
]]

local genv = (type(getgenv) == "function" and getgenv()) or _G

-- ===================================================================
--  Cấu hình
-- ===================================================================
local CFG = {
    ascii      = false,
    autoLoadIY = true,
    iyUrl      = "https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source",
    toggleKey  = "RightShift",
    scale      = 1,
    maxResults = 100,
    waitIY     = 20,
}
if type(genv.IYPanelConfig) == "table" then
    for k, v in pairs(genv.IYPanelConfig) do CFG[k] = v end
end

-- chạy lại file này thì bảng cũ được thay thế
if type(genv.IYPanel) == "table" and type(genv.IYPanel.Destroy) == "function" then
    pcall(genv.IYPanel.Destroy)
end

-- ===================================================================
--  Dịch vụ Roblox
-- ===================================================================
local cloneref = (type(cloneref) == "function") and cloneref or function(o) return o end
local function svc(name) return cloneref(game:GetService(name)) end
local Players   = svc("Players")
local UIS       = svc("UserInputService")
local Workspace = svc("Workspace")
local LP        = Players.LocalPlayer

-- ===================================================================
--  Tiện ích chung
-- ===================================================================
local function clamp(v, a, b)
    if v < a then return a elseif v > b then return b end
    return v
end

local function trim(s)
    return (tostring(s):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function fmt(v)
    if v ~= v then return "0" end
    if math.abs(v) >= 1e15 then return string.format("%.0f", v) end
    if math.abs(v - math.floor(v + 0.5)) < 1e-9 then
        return string.format("%d", math.floor(v + 0.5))
    end
    local s = string.format("%.2f", v)
    s = s:gsub("0+$", ""):gsub("%.$", "")
    return s
end

-- bỏ dấu tiếng Việt (chỉ dùng khi CFG.ascii = true)
local ACC_L = "àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ"
local ACC_U = "ÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴÈÉẸẺẼÊỀẾỆỂỄÌÍỊỈĨÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠÙÚỤỦŨƯỪỨỰỬỮỲÝỴỶỸĐ"
local ACC_TO = string.rep("a", 17) .. string.rep("e", 11) .. string.rep("i", 5)
    .. string.rep("o", 17) .. string.rep("u", 11) .. string.rep("y", 5) .. "d"
local accMap
local function stripAccents(s)
    local ok, res = pcall(function()
        if not accMap then
            accMap = {}
            local function add(from, to)
                local i = 0
                for _, c in utf8.codes(from) do
                    i = i + 1
                    accMap[c] = to:byte(i)
                end
            end
            add(ACC_L, ACC_TO)
            add(ACC_U, ACC_TO:upper())
        end
        local out = {}
        for _, c in utf8.codes(s) do
            out[#out + 1] = utf8.char(accMap[c] or c)
        end
        return table.concat(out)
    end)
    if ok then return res end
    return s
end

local function T(s)
    if CFG.ascii and type(s) == "string" then return stripAccents(s) end
    return s
end

local function randName()
    local t = {}
    for i = 1, 12 do t[i] = string.char(math.random(97, 122)) end
    return table.concat(t)
end

-- ===================================================================
--  Màu sắc, font
-- ===================================================================
local C = {
    bg        = Color3.fromRGB(20, 22, 29),
    panel     = Color3.fromRGB(28, 31, 41),
    item      = Color3.fromRGB(40, 44, 58),
    accent    = Color3.fromRGB(88, 140, 255),
    accentDim = Color3.fromRGB(52, 84, 150),
    accentHi  = Color3.fromRGB(122, 166, 255),
    warn      = Color3.fromRGB(150, 98, 44),
    on        = Color3.fromRGB(62, 190, 122),
    onDim     = Color3.fromRGB(36, 96, 68),
    off       = Color3.fromRGB(84, 90, 108),
    text      = Color3.fromRGB(236, 239, 246),
    sub       = Color3.fromRGB(150, 158, 178),
    bad       = Color3.fromRGB(214, 78, 78),
    line      = Color3.fromRGB(58, 64, 82),
}
local FONT, FONTB = Enum.Font.SourceSans, Enum.Font.SourceSansBold
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right

-- ===================================================================
--  Trạng thái dùng chung
-- ===================================================================
local ui         = {}                 -- tham chiếu giao diện (status, dot...)
local sel        = {player = nil, listeners = {}}   -- người chơi đang chọn
local pickers    = {}                 -- các ô chọn người chơi đã tạo
local toggleList = {}                 -- mọi công tắc (để "Tắt tất cả")
local conns      = {}                 -- kết nối toàn cục, hủy khi đóng bảng
local order      = {}                 -- bộ đếm LayoutOrder cho mỗi khung
local setIY                           -- cập nhật chấm/nhãn trạng thái IY (định nghĩa sau)

local function gconnect(sig, fn)
    local c = sig:Connect(fn)
    conns[#conns + 1] = c
    return c
end

local function nextOrder(container)
    order[container] = (order[container] or 0) + 1
    return order[container]
end

-- ===================================================================
--  Dựng giao diện: hàm nhỏ
-- ===================================================================
local function new(class, props, kids)
    local o = Instance.new(class)
    local parent
    for k, v in pairs(props or {}) do
        if k == "Parent" then
            parent = v
        else
            if (k == "Text" or k == "PlaceholderText") and type(v) == "string" then v = T(v) end
            o[k] = v
        end
    end
    if kids then
        for _, c in ipairs(kids) do c.Parent = o end
    end
    if parent then o.Parent = parent end
    return o
end

local function round(o, r)
    new("UICorner", {CornerRadius = UDim.new(0, r or 6), Parent = o})
    return o
end

local function outline(o, col)
    new("UIStroke", {Color = col or C.line, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = o})
    return o
end

local function pad(o, l, r, t, b)
    new("UIPadding", {
        PaddingLeft = UDim.new(0, l or 0), PaddingRight = UDim.new(0, r or l or 0),
        PaddingTop = UDim.new(0, t or 0), PaddingBottom = UDim.new(0, b or t or 0),
        Parent = o,
    })
end

local function vlist(o, gap)
    return new("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, gap or 6), Parent = o})
end

local function txt(parent, text, size, color, font, align, extra)
    local p = {
        BackgroundTransparency = 1, BorderSizePixel = 0, Text = text, TextSize = size or 15,
        TextColor3 = color or C.text, Font = font or FONT, TextXAlignment = align or LEFT, Parent = parent,
    }
    for k, v in pairs(extra or {}) do p[k] = v end
    return new("TextLabel", p)
end

-- ===================================================================
--  Gọi lệnh IY
-- ===================================================================
local function iyExec()
    return genv.execCmd or execCmd
end

local function setStatus(text, ok)
    if not ui.status then return end
    ui.status.Text = T(tostring(text))
    ui.status.TextColor3 = (ok == false) and C.bad or C.sub
end

-- Đối số chọn đúng 1 người: IY khớp "@tên" theo kiểu tiền tố, nên loại trừ
-- những người có tên bắt đầu bằng tên người được chọn (vd Bob và Bobby).
local function playerArg(p)
    if not p or not p.Parent then return nil end
    local n = p.Name
    local arg = "@" .. n
    local ln = n:lower()
    for _, o in ipairs(Players:GetPlayers()) do
        if o ~= p and #o.Name > #n and o.Name:lower():sub(1, #n) == ln then
            arg = arg .. "-@" .. o.Name
        end
    end
    return arg
end

local function expand(cmd)
    if type(cmd) == "function" then cmd = cmd() end
    if type(cmd) ~= "string" then return nil end
    if cmd:find("{p}", 1, true) then
        local a = playerArg(sel.player)
        if not a then
            setStatus("Hãy chọn một người chơi trước", false)
            for _, P in ipairs(pickers) do P.flash() end
            return nil
        end
        cmd = cmd:gsub("{p}", function() return a end)
    end
    return cmd
end

local function run(cmd)
    cmd = expand(cmd)
    if not cmd then return false end
    local f = iyExec()
    if not f then
        setStatus("Chưa tìm thấy Infinite Yield", false)
        return false
    end
    if ui.iyState ~= "ready" and setIY then setIY("ready") end
    local ok, err = pcall(f, cmd, nil, false)
    if ok then setStatus(cmd, true) else setStatus(tostring(err), false) end
    return ok
end

local function setSelected(pl)
    sel.player = pl
    for _, f in ipairs(sel.listeners) do pcall(f) end
end

-- ===================================================================
--  Cửa sổ chính
-- ===================================================================
local TITLE_H, FOOT_H, SIDE_W = 34, 24, 112
local W, H = 540, 350

local function mountGui(g)
    if type(syn) == "table" and type(syn.protect_gui) == "function" then pcall(syn.protect_gui, g) end
    local parent
    if type(gethui) == "function" then
        local ok, h = pcall(gethui)
        if ok then parent = h end
    end
    if not parent then
        local ok, cg = pcall(function() return svc("CoreGui") end)
        if ok then parent = cg end
    end
    if parent then
        local ok = pcall(function() g.Parent = parent end)
        if ok and g.Parent then return end
    end
    g.Parent = LP:WaitForChild("PlayerGui")
end

local cam = Workspace.CurrentCamera
local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
local fit = math.max(0.4, math.min(1, (vp.X - 12) / W, (vp.Y - 12) / H))
local curScale = fit * CFG.scale

local gui = new("ScreenGui", {
    Name = randName(), ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 99999, IgnoreGuiInset = true,
})
mountGui(gui)

-- holder không có UIScale: kéo thả bằng pixel màn hình cho chính xác
local holder = new("Frame", {
    Name = "Holder", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(0, 0, 0, 0),
    Position = UDim2.new(0, math.floor((vp.X - W * curScale) / 2), 0, math.floor((vp.Y - H * curScale) / 2)),
    Parent = gui,
})
local main = new("Frame", {
    Name = "Main", BackgroundColor3 = C.bg, BorderSizePixel = 0, Size = UDim2.new(0, W, 0, H),
    Active = true, ClipsDescendants = true, Parent = holder,
})
local uiscale = new("UIScale", {Scale = curScale, Parent = main})
round(main, 10)
outline(main)

local bar = new("Frame", {Name = "Bar", BackgroundColor3 = C.panel, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, TITLE_H), Parent = main})
txt(bar, "IY Panel", 17, C.text, FONTB, nil, {Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(0, 74, 1, 0)})
txt(bar, "Infinite Yield", 13, C.sub, FONT, nil, {Position = UDim2.new(0, 88, 0, 0), Size = UDim2.new(0, 150, 1, 0)})
local function barBtn(text, x, color)
    return round(new("TextButton", {
        Text = text, Font = FONTB, TextSize = 18, TextColor3 = C.text, BackgroundColor3 = color,
        BorderSizePixel = 0, Size = UDim2.new(0, 30, 0, 24), Position = UDim2.new(1, x, 0.5, -12), Parent = bar,
    }), 5)
end
local bMin   = barBtn("-", -70, C.item)
local bClose = barBtn("×", -36, C.bad)

local body = new("Frame", {
    Name = "Body", BackgroundTransparency = 1, BorderSizePixel = 0,
    Position = UDim2.new(0, 0, 0, TITLE_H), Size = UDim2.new(1, 0, 1, -TITLE_H), Parent = main,
})
local side = new("Frame", {Name = "Side", BackgroundColor3 = C.panel, BorderSizePixel = 0, Size = UDim2.new(0, SIDE_W, 1, -FOOT_H), Parent = body})
vlist(side, 3)
pad(side, 6, 6, 6, 6)
local content = new("Frame", {
    Name = "Content", BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true,
    Position = UDim2.new(0, SIDE_W, 0, 0), Size = UDim2.new(1, -SIDE_W, 1, -FOOT_H), Parent = body,
})
local foot = new("Frame", {
    Name = "Foot", BackgroundColor3 = C.panel, BorderSizePixel = 0,
    Position = UDim2.new(0, 0, 1, -FOOT_H), Size = UDim2.new(1, 0, 0, FOOT_H), Parent = body,
})
ui.dot = round(new("Frame", {Size = UDim2.new(0, 10, 0, 10), Position = UDim2.new(0, 10, 0.5, -5), BackgroundColor3 = C.off, BorderSizePixel = 0, Parent = foot}), 5)
ui.iy = txt(foot, "IY: đang tải...", 13, C.sub, FONTB, nil, {Position = UDim2.new(0, 26, 0, 0), Size = UDim2.new(0, 110, 1, 0)})
ui.status = txt(foot, "Sẵn sàng", 13, C.sub, FONT, nil, {
    Position = UDim2.new(0, 140, 0, 0), Size = UDim2.new(1, -148, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd,
})

setIY = function(state)
    ui.iyState = state
    local col, text = C.off, "IY: đang tải..."
    if state == "ready" then
        col, text = C.on, "IY: sẵn sàng"
    elseif state == "missing" then
        col, text = C.bad, "IY: không thấy"
    end
    ui.dot.BackgroundColor3 = col
    ui.iy.Text = T(text)
end

-- giữ cửa sổ/nút nổi trong màn hình
local function keepOnScreen(target, w)
    local c = Workspace.CurrentCamera
    local v = (c and c.ViewportSize) or Vector2.new(1280, 720)
    local p = target.Position
    target.Position = UDim2.new(0, clamp(p.X.Offset, 40 - w, v.X - 40), 0, clamp(p.Y.Offset, 0, v.Y - 30))
end

-- kéo thả bằng chuột hoặc cảm ứng; nếu chỉ chạm (không kéo) thì gọi onTap
local function draggable(handle, target, getWidth, onTap)
    local dragging, moved, startPt, startPos = false, false, nil, nil
    handle.InputBegan:Connect(function(input)
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
            dragging, moved = true, false
            startPt, startPos = input.Position, target.Position
        end
    end)
    gconnect(UIS.InputChanged, function(input)
        if not dragging then return end
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch then
            local dx, dy = input.Position.X - startPt.X, input.Position.Y - startPt.Y
            if math.abs(dx) + math.abs(dy) > 6 then moved = true end
            if moved then
                target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + dx, startPos.Y.Scale, startPos.Y.Offset + dy)
            end
        end
    end)
    gconnect(UIS.InputEnded, function(input)
        if not dragging then return end
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
            dragging = false
            if moved then keepOnScreen(target, getWidth()) elseif onTap then onTap() end
        end
    end)
end

local api = {}
local destroyed = false
local function destroy()
    if destroyed then return end
    destroyed = true
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    pcall(function() gui:Destroy() end)
    if genv.IYPanel == api then genv.IYPanel = nil end
end

draggable(bar, holder, function() return W * uiscale.Scale end)

local minimized = false
bMin.MouseButton1Click:Connect(function()
    minimized = not minimized
    body.Visible = not minimized
    main.Size = minimized and UDim2.new(0, W, 0, TITLE_H) or UDim2.new(0, W, 0, H)
end)
bClose.MouseButton1Click:Connect(function() holder.Visible = false end)

local function toggleVisible() holder.Visible = not holder.Visible end

-- nút nổi để mở/ẩn bảng (điện thoại không có phím tắt)
local fab = round(new("TextButton", {
    Name = "Fab", Text = "Menu", Font = FONTB, TextSize = 14, TextColor3 = Color3.new(1, 1, 1),
    BackgroundColor3 = C.accent, BackgroundTransparency = 0.1, BorderSizePixel = 0, AutoButtonColor = false,
    Size = UDim2.new(0, 46, 0, 46), Position = UDim2.new(0, 10, 0, math.floor(vp.Y / 2)), Parent = gui,
}), 23)
draggable(fab, fab, function() return 46 end, toggleVisible)

do
    local ok, kc = pcall(function() return Enum.KeyCode[CFG.toggleKey] end)
    if ok and kc then
        gconnect(UIS.InputBegan, function(input, processed)
            if not processed and input.KeyCode == kc then toggleVisible() end
        end)
    end
end

-- ===================================================================
--  Khung cuộn có thanh cuộn to: nút ^ / v (giữ để cuộn liên tục), thanh kéo lớn,
--  chạm vào rãnh để nhảy một trang. Thanh cuộn gốc của Roblox bị tắt (quá mảnh).
-- ===================================================================
local RAIL_W, RAIL_BTN, MIN_THUMB = 44, 44, 54

local function isPress(input)
    local t = input.UserInputType
    return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
end

local function isMove(input)
    local t = input.UserInputType
    return t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch
end

-- trả về: khung ngoài (box), khung cuộn (scroll)
-- props: Name, Position, Size, Visible, LayoutOrder, bg (màu nền nếu muốn có nền bo góc)
local function makeScroller(parent, props)
    props = props or {}
    local box = new("Frame", {
        Name = props.Name or "Scroller", BorderSizePixel = 0,
        BackgroundColor3 = props.bg or C.bg, BackgroundTransparency = props.bg and 0 or 1,
        Position = props.Position or UDim2.new(0, 0, 0, 0), Size = props.Size or UDim2.new(1, 0, 1, 0),
        Visible = props.Visible ~= false, LayoutOrder = props.LayoutOrder or 0, Parent = parent,
    })
    if props.bg then round(box, 6) end
    local scroll = new("ScrollingFrame", {
        Name = "Scroll", BackgroundTransparency = 1, BorderSizePixel = 0,
        Size = UDim2.new(1, -(RAIL_W + 4), 1, 0), CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 0,
        ScrollingDirection = Enum.ScrollingDirection.Y, Parent = box,
    })
    local rail = round(new("Frame", {
        Name = "Rail", BackgroundColor3 = C.panel, BorderSizePixel = 0,
        Position = UDim2.new(1, -RAIL_W, 0, 0), Size = UDim2.new(0, RAIL_W, 1, 0), Parent = box,
    }), 8)
    local function railBtn(text, pos)
        return round(new("TextButton", {
            Text = text, Font = FONTB, TextSize = 22, TextColor3 = C.text, BackgroundColor3 = C.item,
            BorderSizePixel = 0, AutoButtonColor = false, Position = pos,
            Size = UDim2.new(1, -6, 0, RAIL_BTN), Parent = rail,
        }), 6)
    end
    local up = railBtn("^", UDim2.new(0, 3, 0, 3))
    local down = railBtn("v", UDim2.new(0, 3, 1, -(RAIL_BTN + 3)))
    local track = round(new("Frame", {
        Name = "Track", BackgroundColor3 = C.bg, BorderSizePixel = 0,
        Position = UDim2.new(0, 3, 0, RAIL_BTN + 6), Size = UDim2.new(1, -6, 1, -(2 * RAIL_BTN + 12)), Parent = rail,
    }), 6)
    local function zone()
        return new("TextButton", {
            Text = "", BackgroundTransparency = 1, BorderSizePixel = 0, AutoButtonColor = false,
            Size = UDim2.new(1, 0, 0, 0), Parent = track,
        })
    end
    local zoneUp, zoneDown = zone(), zone()
    local thumb = round(new("TextButton", {
        Name = "Thumb", Text = "=", Font = FONTB, TextSize = 20, TextColor3 = Color3.new(1, 1, 1),
        BackgroundColor3 = C.accent, BorderSizePixel = 0, AutoButtonColor = false,
        Size = UDim2.new(1, 0, 0, MIN_THUMB), Parent = track,
    }), 6)

    local learned            -- CanvasPosition lớn nhất engine cho phép (đo bằng cách kẹp thử)
    local calibrating, drag = false, nil

    -- AbsoluteSize tính theo pixel màn hình (đã nhân UIScale); CanvasPosition theo đơn vị cục bộ.
    local function scl()
        local s = uiscale.Scale
        if type(s) ~= "number" or s <= 0 then return 1 end
        return s
    end
    local function sizes()
        return scroll.AbsoluteWindowSize.Y, scroll.AbsoluteCanvasSize.Y
    end
    local function maxPos()
        if learned then return learned end
        local w, c = sizes()
        return math.max(0, (c - w) / scl())
    end
    -- Không dựa hoàn toàn vào phép chia UIScale: thử đặt CanvasPosition rất lớn, engine tự kẹp
    -- về mức cuối cùng, đọc lại để biết giới hạn thật rồi trả vị trí cũ.
    local function calibrate()
        if calibrating then return end
        calibrating = true
        learned = nil
        local w, c = sizes()
        if c - w > 1 then
            pcall(function()
                local cp = scroll.CanvasPosition
                scroll.CanvasPosition = Vector2.new(cp.X, 1e7)
                local got = scroll.CanvasPosition.Y
                scroll.CanvasPosition = cp
                if got > 0 and got < 1e7 - 1 then learned = got end
            end)
        end
        calibrating = false
    end

    local function refresh()
        local trackH = track.AbsoluteSize.Y / scl()
        if trackH <= 0 then return end
        local w, c = sizes()
        local mx = maxPos()
        local live = (c - w > 1) and mx > 0.5 and c > 0
        local thumbH, posL = trackH, 0
        if live then
            thumbH = math.min(trackH, clamp(trackH * (w / c), MIN_THUMB, trackH))
            posL = (trackH - thumbH) * clamp(scroll.CanvasPosition.Y / mx, 0, 1)
        end
        thumb.Size = UDim2.new(1, 0, 0, thumbH)
        thumb.Position = UDim2.new(0, 0, 0, posL)
        zoneUp.Size = UDim2.new(1, 0, 0, posL)
        zoneDown.Position = UDim2.new(0, 0, 0, posL + thumbH)
        zoneDown.Size = UDim2.new(1, 0, 0, math.max(0, trackH - posL - thumbH))
        if not drag then thumb.BackgroundColor3 = live and C.accent or C.off end
        thumb.Text = live and "=" or ""
        up.TextColor3 = live and C.text or C.sub
        down.TextColor3 = live and C.text or C.sub
    end

    local function setY(y)
        scroll.CanvasPosition = Vector2.new(0, clamp(y, 0, maxPos()))
    end
    local function pageSize()
        local w, c = sizes()
        local mx = maxPos()
        if c - w > 1 and mx > 0 then return w * mx / (c - w) end
        return w / scl()
    end
    local function scrollBy(frac)       -- frac: phần của một trang (âm = lên)
        setY(scroll.CanvasPosition.Y + frac * pageSize())
    end

    -- nút ^ / v: bấm = cuộn gần nửa trang, giữ = cuộn liên tục
    local holdToken, holdBtn = 0, nil
    local function endHold()
        holdToken = holdToken + 1
        if holdBtn then
            holdBtn.BackgroundColor3 = C.item
            holdBtn = nil
        end
    end
    local function beginHold(btn, dir)
        endHold()
        holdBtn = btn
        btn.BackgroundColor3 = C.accentDim
        local my = holdToken
        scrollBy(dir * 0.6)
        local function tick()
            if my ~= holdToken then return end
            scrollBy(dir * 0.12)
            task.delay(0.05, tick)
        end
        task.delay(0.35, tick)
    end
    up.InputBegan:Connect(function(input) if isPress(input) then beginHold(up, -1) end end)
    down.InputBegan:Connect(function(input) if isPress(input) then beginHold(down, 1) end end)
    gconnect(UIS.InputEnded, function(input) if isPress(input) then endHold() end end)

    -- chạm vào rãnh phía trên/dưới thanh kéo: nhảy một trang
    zoneUp.MouseButton1Click:Connect(function() scrollBy(-0.9) end)
    zoneDown.MouseButton1Click:Connect(function() scrollBy(0.9) end)

    -- kéo thanh: chỉ dùng độ dời của ngón tay/chuột nên không phụ thuộc gốc tọa độ (GUI inset)
    thumb.InputBegan:Connect(function(input)
        if not isPress(input) then return end
        local mx = maxPos()
        if mx <= 0.5 then return end
        drag = {input = input, y = input.Position.Y, pos = scroll.CanvasPosition.Y, mx = mx}
        thumb.BackgroundColor3 = C.accentHi
    end)
    gconnect(UIS.InputChanged, function(input)
        if not drag or not isMove(input) then return end
        if input.UserInputType == Enum.UserInputType.Touch and input ~= drag.input then return end
        local range = track.AbsoluteSize.Y - thumb.AbsoluteSize.Y
        if range <= 1 then return end
        local f = clamp(drag.pos / drag.mx + (input.Position.Y - drag.y) / range, 0, 1)
        setY(f * drag.mx)
    end)
    gconnect(UIS.InputEnded, function(input)
        if not drag or not isPress(input) then return end
        if input.UserInputType == Enum.UserInputType.Touch and input ~= drag.input then return end
        drag = nil
        refresh()
    end)

    local function onCanvas()
        calibrate()
        refresh()
    end
    pcall(function() scroll:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(onCanvas) end)
    pcall(function() scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(onCanvas) end)
    pcall(function() scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(refresh) end)
    pcall(function() track:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh) end)
    task.delay(0.2, onCanvas)
    return box, scroll
end

-- ===================================================================
--  Tab
-- ===================================================================
local tabs = {}
local function selectTab(id)
    for _, t in ipairs(tabs) do
        local on = (t.id == id)
        t.page.Visible = on
        t.btn.BackgroundColor3 = on and C.accentDim or C.panel
        t.btn.TextColor3 = on and C.text or C.sub
        if on and t.onShow then pcall(t.onShow) end
    end
end

local function addTab(id, name, plain, onShow)
    local btn = new("TextButton", {
        Name = id, BackgroundColor3 = C.panel, BorderSizePixel = 0, AutoButtonColor = false,
        Size = UDim2.new(1, 0, 0, 32), Text = name, Font = FONTB, TextSize = 14, TextColor3 = C.sub,
        TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = #tabs + 1, Parent = side,
    })
    round(btn, 6)
    pad(btn, 10, 4, 0, 0)
    -- frame: khung hiện/ẩn khi đổi tab; page: nơi tab builder thêm nội dung
    local frame, page
    if plain then
        frame = new("Frame", {Name = id, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, 0), Visible = false, Parent = content})
        page = frame
    else
        frame, page = makeScroller(content, {Name = id, Visible = false})
        vlist(page, 6)
        pad(page, 8, 6, 8, 12)
    end
    tabs[#tabs + 1] = {id = id, btn = btn, page = frame, onShow = onShow}
    btn.MouseButton1Click:Connect(function() selectTab(id) end)
    return page, frame
end

-- ===================================================================
--  Thành phần: tiêu đề, ghi chú, hàng, công tắc, nút, thanh trượt
-- ===================================================================
local function section(page, text)
    return txt(page, text, 15, C.accent, FONTB, nil, {Size = UDim2.new(1, 0, 0, 24), LayoutOrder = nextOrder(page)})
end

local function note(page, text)
    return txt(page, text, 13, C.sub, FONT, nil, {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
        TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = nextOrder(page),
    })
end

local function row(page, h, clickable)
    local o = new(clickable and "TextButton" or "Frame", {
        BackgroundColor3 = C.item, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, h or 38),
        LayoutOrder = nextOrder(page), Parent = page,
    })
    if clickable then o.Text = "" end
    round(o, 6)
    return o
end

local function addToggle(page, text, onCmd, offCmd)
    local f = row(page, 40, true)
    txt(f, text, 15, C.text, FONT, nil, {
        Position = UDim2.new(0, 10, 0, 0), Size = UDim2.new(1, -78, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local track = round(new("Frame", {
        Size = UDim2.new(0, 48, 0, 26), Position = UDim2.new(1, -58, 0.5, -13),
        BackgroundColor3 = C.off, BorderSizePixel = 0, Parent = f,
    }), 13)
    local knob = round(new("Frame", {
        Size = UDim2.new(0, 22, 0, 22), Position = UDim2.new(0, 2, 0.5, -11),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = track,
    }), 11)
    local t = {state = false, offCmd = offCmd}
    local function paint()
        track.BackgroundColor3 = t.state and C.on or C.off
        knob.Position = t.state and UDim2.new(1, -24, 0.5, -11) or UDim2.new(0, 2, 0.5, -11)
    end
    function t.set(v)
        t.state = v and true or false
        paint()
    end
    f.MouseButton1Click:Connect(function()
        local want = not t.state
        if run(want and onCmd or offCmd) then
            t.state = want
            paint()
        end
    end)
    toggleList[#toggleList + 1] = t
    return t
end

-- gắn hành vi cho nút: xác nhận 2 lần (confirm), đánh dấu đã chạy (latch)
local function wire(btn, text, cmd, opts)
    opts = opts or {}
    local armed = false
    btn.MouseButton1Click:Connect(function()
        if opts.confirm and not armed then
            armed = true
            btn.Text = T("Bấm lại để xác nhận")
            btn.BackgroundColor3 = C.bad
            task.delay(3, function()
                if armed then
                    armed = false
                    btn.Text = T(text)
                    btn.BackgroundColor3 = C.item
                end
            end)
            return
        end
        armed = false
        btn.Text = T(text)
        local ok
        if type(cmd) == "function" then
            ok = (cmd() ~= false)
        else
            ok = run(cmd)
        end
        btn.BackgroundColor3 = (ok and opts.latch) and C.onDim or C.item
    end)
end

local function btnFace(parent, text, h)
    return round(new("TextButton", {
        BackgroundColor3 = C.item, BorderSizePixel = 0, Text = text, Font = FONTB, TextSize = 15,
        TextColor3 = C.text, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, 0, 0, h or 36), Parent = parent,
    }), 6)
end

local function addButton(page, text, cmd, opts)
    local b = btnFace(page, text, 40)
    b.LayoutOrder = nextOrder(page)
    wire(b, text, cmd, opts)
    return b
end

local function addGrid(page)
    local g = new("Frame", {
        BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder(page), Parent = page,
    })
    new("UIGridLayout", {
        CellSize = UDim2.new(0.5, -4, 0, 38), CellPadding = UDim2.new(0, 8, 0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder, Parent = g,
    })
    return g
end

local function gridBtn(g, text, cmd, opts)
    local b = btnFace(g, text, 38)
    b.LayoutOrder = nextOrder(g)
    wire(b, text, cmd, opts)
    return b
end

-- thanh trượt + ô nhập số. cmdFn(giá trị) trả về chuỗi lệnh IY (hoặc nil nếu tự xử lý)
local function addSlider(page, text, minV, maxV, defV, step, cmdFn)
    -- hàng cao, núm lớn và vùng chạm rộng để kéo bằng ngón tay
    local f = row(page, 68, false)
    txt(f, text, 15, C.text, FONT, nil, {
        Position = UDim2.new(0, 10, 0, 5), Size = UDim2.new(1, -104, 0, 26), TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local box = round(new("TextBox", {
        Position = UDim2.new(1, -88, 0, 4), Size = UDim2.new(0, 78, 0, 28), BackgroundColor3 = C.bg,
        BorderSizePixel = 0, Text = fmt(defV), Font = FONTB, TextSize = 15, TextColor3 = C.text,
        ClearTextOnFocus = false, Parent = f,
    }), 5)
    local bar_ = round(new("Frame", {
        Position = UDim2.new(0, 18, 0, 49), Size = UDim2.new(1, -36, 0, 10),
        BackgroundColor3 = C.off, BorderSizePixel = 0, Parent = f,
    }), 5)
    local fill = round(new("Frame", {Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.accent, BorderSizePixel = 0, Parent = bar_}), 5)
    local knob = round(new("Frame", {
        Size = UDim2.new(0, 28, 0, 28), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = bar_,
    }), 14)
    local hit = new("TextButton", {
        Position = UDim2.new(0, 0, 0, 34), Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1,
        BorderSizePixel = 0, Text = "", AutoButtonColor = false, Parent = f,
    })

    local s = {value = defV}
    local function paint()
        local p = 0
        if maxV > minV then p = clamp((s.value - minV) / (maxV - minV), 0, 1) end
        fill.Size = UDim2.new(p, 0, 1, 0)
        knob.Position = UDim2.new(p, 0, 0.5, 0)
        box.Text = fmt(s.value)
    end
    local function commit()
        local c = cmdFn and cmdFn(s.value)
        if c then run(c) end
    end
    function s.set(v)
        s.value = v
        paint()
    end

    local dragging = false
    local function fromX(x)
        local w = bar_.AbsoluteSize.X
        if w <= 0 then return end
        local p = clamp((x - bar_.AbsolutePosition.X) / w, 0, 1)
        local v = minV + (maxV - minV) * p
        if step and step > 0 then v = math.floor(v / step + 0.5) * step end
        s.value = v
        paint()
    end
    hit.InputBegan:Connect(function(input)
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
            dragging = true
            page.ScrollingEnabled = false
            fromX(input.Position.X)
        end
    end)
    gconnect(UIS.InputChanged, function(input)
        if not dragging then return end
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch then fromX(input.Position.X) end
    end)
    gconnect(UIS.InputEnded, function(input)
        if not dragging then return end
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
            dragging = false
            page.ScrollingEnabled = true
            commit()
        end
    end)
    box.FocusLost:Connect(function()
        local v = tonumber(trim(box.Text))
        if v and (v ~= v or math.abs(v) > 1e12) then v = nil end   -- bỏ NaN/inf/quá lớn
        if v then s.value = v end
        paint()
        if v then commit() end
    end)
    paint()
    return s
end

-- ===================================================================
--  Ô chọn người chơi (nút ẩn: bấm để mở danh sách)
-- ===================================================================
local thumbCache = {}
local function loadThumb(img, userId)
    if thumbCache[userId] then
        img.Image = thumbCache[userId]
        return
    end
    task.spawn(function()
        local ok, content = pcall(function()
            return (Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48))
        end)
        if ok and content then
            thumbCache[userId] = content
            pcall(function() img.Image = content end)
        end
    end)
end

local PICK_HINT = "Chọn người chơi (bấm để mở danh sách)"

local function addPicker(parent, layoutOrder)
    local holder_ = new("Frame", {
        BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = layoutOrder or nextOrder(parent), Parent = parent,
    })
    vlist(holder_, 4)
    local head = round(new("TextButton", {
        BackgroundColor3 = C.item, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 42), Text = "", LayoutOrder = 1, Parent = holder_,
    }), 6)
    local avatar = round(new("ImageLabel", {
        BackgroundColor3 = C.bg, BorderSizePixel = 0, Size = UDim2.new(0, 30, 0, 30),
        Position = UDim2.new(0, 6, 0.5, -15), Image = "", Parent = head,
    }), 15)
    local headText = txt(head, PICK_HINT, 15, C.text, FONTB, nil, {
        Position = UDim2.new(0, 44, 0, 0), Size = UDim2.new(1, -52, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd,
    })
    -- danh sách người chơi cũng có thanh cuộn to
    local listBox, list = makeScroller(holder_, {
        Name = "PickList", bg = C.bg, Size = UDim2.new(1, 0, 0, 184), Visible = false, LayoutOrder = 2,
    })
    vlist(list, 2)
    pad(list, 4, 2, 4, 4)

    local P = {frame = holder_, head = head}

    local function paintHead()
        local pl = sel.player
        if pl and pl.Parent then
            headText.Text = T(pl.DisplayName .. "  (@" .. pl.Name .. ")")
            head.BackgroundColor3 = C.accentDim
            avatar.Image = ""
            loadThumb(avatar, pl.UserId)
        else
            headText.Text = T(PICK_HINT)
            head.BackgroundColor3 = C.item
            avatar.Image = ""
        end
    end

    local function rebuild()
        for _, ch in ipairs(list:GetChildren()) do
            if ch:IsA("TextButton") then ch:Destroy() end
        end
        local clear = round(new("TextButton", {
            BackgroundColor3 = C.item, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 34), Text = "- Bỏ chọn -",
            Font = FONT, TextSize = 15, TextColor3 = C.sub, LayoutOrder = 0, Parent = list,
        }), 5)
        clear.MouseButton1Click:Connect(function()
            setSelected(nil)
            listBox.Visible = false
        end)
        local items = Players:GetPlayers()
        table.sort(items, function(a, b)
            if (a == LP) ~= (b == LP) then return b == LP end
            local x, y = a.DisplayName:lower(), b.DisplayName:lower()
            if x ~= y then return x < y end
            return a.Name:lower() < b.Name:lower()
        end)
        for i, pl in ipairs(items) do
            local b = round(new("TextButton", {
                BackgroundColor3 = (pl == sel.player) and C.accentDim or C.item, BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 38), Text = "", LayoutOrder = i, Parent = list,
            }), 5)
            local img = round(new("ImageLabel", {
                BackgroundColor3 = C.bg, BorderSizePixel = 0, Size = UDim2.new(0, 28, 0, 28),
                Position = UDim2.new(0, 6, 0.5, -14), Image = "", Parent = b,
            }), 14)
            loadThumb(img, pl.UserId)
            txt(b, pl.DisplayName, 14, C.text, FONTB, nil, {
                Position = UDim2.new(0, 42, 0, 0), Size = UDim2.new(0.5, -44, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd,
            })
            txt(b, "@" .. pl.Name .. ((pl == LP) and "  (bạn)" or ""), 13, C.sub, FONT, RIGHT, {
                Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(0.5, -8, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd,
            })
            b.MouseButton1Click:Connect(function()
                setSelected(pl)
                listBox.Visible = false
            end)
        end
    end

    function P.refreshIfOpen()
        if listBox.Visible then rebuild() end
    end
    function P.flash()
        head.BackgroundColor3 = C.bad
        task.delay(0.6, paintHead)
    end

    head.MouseButton1Click:Connect(function()
        listBox.Visible = not listBox.Visible
        if listBox.Visible then rebuild() end
    end)
    sel.listeners[#sel.listeners + 1] = function()
        paintHead()
        P.refreshIfOpen()
    end
    pickers[#pickers + 1] = P
    paintHead()
    return P
end

gconnect(Players.PlayerAdded, function()
    for _, P in ipairs(pickers) do P.refreshIfOpen() end
end)
gconnect(Players.PlayerRemoving, function(pl)
    if sel.player == pl then setSelected(nil) end
    task.delay(0.3, function()
        for _, P in ipairs(pickers) do P.refreshIfOpen() end
    end)
end)

-- ===================================================================
--  Điểm mốc (waypoint) do bảng quản lý
-- ===================================================================
local function buildWaypoints(page)
    local box = new("Frame", {
        BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder(page), Parent = page,
    })
    vlist(box, 4)
    local names, counter = {}, 0

    local function rebuild()
        for _, ch in ipairs(box:GetChildren()) do
            if ch:IsA("GuiObject") then ch:Destroy() end
        end
        for i, name in ipairs(names) do
            local r = round(new("Frame", {
                BackgroundColor3 = C.item, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 38), LayoutOrder = i, Parent = box,
            }), 6)
            txt(r, "Điểm " .. name, 15, C.text, FONT, nil, {Position = UDim2.new(0, 10, 0, 0), Size = UDim2.new(1, -200, 1, 0)})
            local group = new("Frame", {
                BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.new(0, 186, 0, 30), Parent = r,
            })
            new("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 4), HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = group,
            })
            local function small(label, color, cmd, ord, onDone)
                local b = round(new("TextButton", {
                    BackgroundColor3 = color, BorderSizePixel = 0, Size = UDim2.new(0, 58, 0, 30), Text = label,
                    Font = FONTB, TextSize = 14, TextColor3 = C.text, LayoutOrder = ord, Parent = group,
                }), 5)
                b.MouseButton1Click:Connect(function()
                    if run(cmd) and onDone then onDone() end
                end)
            end
            small("Tới", C.accentDim, "waypoint " .. name, 1)
            small("Tween", C.accentDim, "tweenwaypoint " .. name, 2)
            small("Xóa", C.bad, "deletewaypoint " .. name, 3, function()
                for k, n in ipairs(names) do
                    if n == name then table.remove(names, k) break end
                end
                rebuild()
            end)
        end
    end

    addButton(page, "+ Lưu vị trí hiện tại", function()
        counter = counter + 1
        local name = "P" .. counter
        if run("setwaypoint " .. name) then
            names[#names + 1] = name
            rebuild()
            return true
        end
        counter = counter - 1
        return false
    end)
    -- danh sách nằm dưới nút lưu: đặt lại thứ tự cho hộp
    box.LayoutOrder = nextOrder(page)
end

-- ===================================================================
--  Tất cả lệnh của IY: chia nhóm, bấm là chạy
-- ===================================================================
-- Lệnh nhắm vào người chơi khác để làm phiền/gây hại: không đưa lên bảng.
local BLOCK = {}
for _, n in ipairs({
    "fling", "unfling", "flyfling", "unflyfling", "walkfling", "unwalkfling", "invisfling",
    "bang", "unbang", "jerk", "carpet", "uncarpet", "headsit", "scare", "spook",
    "clientbring", "cbring", "loopbring", "unloopbring", "handlekill", "hkill",
    "hitbox", "headsize", "reach", "boxreach", "loopoof", "unloopoof", "inviteprompt",
    "tpunanchored", "tpua", "fakeout", "spam", "unspam", "nospam", "spamspeed",
    "pmspam", "unpmspam", "nopmspam", "clickfor", "unclickfor", "clicktype",
}) do BLOCK[n] = true end

-- Lệnh khó hoàn tác hoặc đưa bạn ra khỏi game: phải bấm 2 lần mới chạy.
local CONFIRM = {}
for _, n in ipairs({
    "exit", "rejoin", "serverhop", "savegame", "clearwaypoints", "cleargamewaypoints", "clraliases",
    "notools", "nilchar", "noroot", "removeterrain", "deletelighting", "deleteinvisparts",
    "clearcharappearance", "split",
}) do CONFIRM[n] = true end

-- IY chỉ ngăn nhóm bằng dòng trống, không đặt tên. Tên nhóm lấy theo lệnh đặc trưng nằm trong nhóm
-- (không phụ thuộc số thứ tự, nên vẫn đúng nếu IY đổi thứ tự hoặc thêm nhóm).
local GROUP_SIGS = {
    {"guiscale",    "Hệ thống và máy chủ"},
    {"noclip",      "Bay và xuyên tường"},
    {"setwaypoint", "Điểm mốc"},
    {"goto",        "Dịch chuyển"},
    {"chatlogs",    "Chat, log, giọng nói"},
    {"esp",         "ESP và X-ray"},
    {"freecam",     "Camera"},
    {"btools",      "Thế giới và part"},
    {"fullbright",  "Ánh sáng"},
    {"inspect",     "Người chơi và âm thanh"},
    {"god",         "Nhân vật"},
    {"animation",   "Animation và emote"},
    {"autoclick",   "Chuột và phím"},
    {"droptools",   "Tool và vật phẩm"},
    {"addalias",    "Bí danh lệnh"},
    {"addplugin",   "Plugin"},
}

-- Lệnh IY có đăng ký nhưng không nằm trong danh sách hiển thị của nó. Chỉ hiện khi IY có lệnh đó.
local HIDDEN_ID, HIDDEN_NAME = "hidden", "Lệnh ẩn của IY"
local HIDDEN_ROWS = {
    {"togglevfly",         "Bật/tắt bay bằng xe (vfly) chỉ với một lệnh."},
    {"togglevnoclip",      "Bật/tắt chế độ xe xuyên vật cản (vnoclip / vclip)."},
    {"toggleinvis",        "Bật/tắt tàng hình (invisible / visible)."},
    {"toggleantifling",    "Bật/tắt antifling: không bị người khác hất văng."},
    {"debug [true/false]", "Bật/tắt chế độ debug của IY: hiện lỗi của lệnh khi chạy."},
}

local function parseUsage(name)
    local s = name:gsub("%s*%b()", "")
    local head, tail = s:match("^(.-)%s*(%[.*)$")
    if not head then head, tail = s, "" end
    local aliases, set = {}, {}
    for a in head:gmatch("[^/]+") do
        a = trim(a)
        if a ~= "" then
            aliases[#aliases + 1] = a
            set[a:lower()] = true
        end
    end
    if #aliases == 0 then return nil end
    local args = {}
    for a in tail:gmatch("%[(.-)%]") do args[#args + 1] = trim(a) end
    local blocked, confirm = false, false
    for _, a in ipairs(aliases) do
        local l = a:lower()
        if BLOCK[l] then blocked = true end
        if CONFIRM[l] then confirm = true end
    end
    return {
        usage = trim(s), main = aliases[1], aliases = aliases, aliasSet = set, args = args,
        blocked = blocked, confirm = confirm,
    }
end

local function cmdExists(name)
    local fc = genv.findCmd or findCmd
    if type(fc) ~= "function" then return false end
    local ok, r = pcall(fc, name)
    return ok and r ~= nil and r ~= false
end

local entries, groups
local function ensureEntries()
    if entries and #entries > 0 then return entries, groups end
    entries, groups = {}, {}
    local src = genv.CMDs or CMDs
    if type(src) == "table" then
        local cur
        for _, r in ipairs(src) do
            if type(r) == "table" and type(r.NAME) == "string" then
                if r.NAME == "" then
                    cur = nil      -- dòng trống = ngăn cách nhóm
                else
                    local e = parseUsage(r.NAME)
                    if e and not e.blocked then
                        if not cur then
                            cur = {id = #groups + 1, name = "Nhóm " .. (#groups + 1), list = {}}
                            groups[#groups + 1] = cur
                        end
                        e.desc = tostring(r.DESC or "")
                        e.search = (r.NAME .. " " .. e.desc):lower()
                        e.names = e.usage:lower()
                        e.group = cur.id
                        e.index = #entries + 1
                        entries[#entries + 1] = e
                        cur.list[#cur.list + 1] = e
                    end
                end
            end
        end
        for _, g in ipairs(groups) do
            local named = false
            for _, sg in ipairs(GROUP_SIGS) do
                if not named then
                    for _, e in ipairs(g.list) do
                        if e.aliasSet[sg[1]] then
                            g.name = sg[2]
                            named = true
                            break
                        end
                    end
                end
            end
        end
        if #entries > 0 then
            local hidden = {}
            for _, h in ipairs(HIDDEN_ROWS) do
                local e = parseUsage(h[1])
                if e and cmdExists(e.main) then
                    e.desc = h[2]
                    e.search = (h[1] .. " " .. h[2]):lower()
                    e.names = e.usage:lower()
                    e.group = HIDDEN_ID
                    e.index = #entries + 1
                    entries[#entries + 1] = e
                    hidden[#hidden + 1] = e
                end
            end
            if #hidden > 0 then
                groups[#groups + 1] = {id = HIDDEN_ID, name = HIDDEN_NAME, list = hidden}
            end
        end
    end
    return entries, groups
end

local function isPlayerArg(ph)
    return ph:lower():find("player", 1, true) ~= nil
end

local function buildBrowser(pg)
    local GB_W = 176
    local top = new("Frame", {
        Name = "Top", BackgroundTransparency = 1, BorderSizePixel = 0,
        Position = UDim2.new(0, 8, 0, 6), Size = UDim2.new(1, -16, 0, 40), Parent = pg,
    })
    local search = round(new("TextBox", {
        Size = UDim2.new(1, -(GB_W + 6), 1, 0), BackgroundColor3 = C.item, BorderSizePixel = 0,
        Text = "", PlaceholderText = "Tìm lệnh (vd: speed, esp, goto...)", PlaceholderColor3 = C.sub, TextColor3 = C.text,
        Font = FONT, TextSize = 15, ClearTextOnFocus = false, TextXAlignment = LEFT, Parent = top,
    }), 6)
    pad(search, 8, 8, 0, 0)
    local groupBtn = round(new("TextButton", {
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, GB_W, 1, 0),
        BackgroundColor3 = C.accentDim, BorderSizePixel = 0, Text = "", Font = FONTB, TextSize = 14,
        TextColor3 = C.text, TextTruncate = Enum.TextTruncate.AtEnd, Parent = top,
    }), 6)

    local BODY_POS, BODY_SIZE = UDim2.new(0, 8, 0, 52), UDim2.new(1, -16, 1, -58)
    local listBox, list = makeScroller(pg, {Name = "ListBox", Position = BODY_POS, Size = BODY_SIZE})
    vlist(list, 4)
    pad(list, 0, 4, 0, 6)
    local groupBox, glist = makeScroller(pg, {Name = "GroupBox", Position = BODY_POS, Size = BODY_SIZE, Visible = false})
    vlist(glist, 4)
    pad(glist, 0, 4, 0, 6)
    local detailBox, detail = makeScroller(pg, {
        Name = "DetailBox", Position = UDim2.new(0, 8, 0, 6), Size = UDim2.new(1, -16, 1, -12), Visible = false,
    })
    vlist(detail, 6)
    pad(detail, 0, 4, 0, 6)

    local view = "list"          -- list | groups | detail
    local function setView(v)
        view = v
        top.Visible = (v ~= "detail")
        listBox.Visible = (v == "list")
        groupBox.Visible = (v == "groups")
        detailBox.Visible = (v == "detail")
    end

    -- ---- màn hình chi tiết / chạy lệnh có tham số ----
    local cur
    local dTitle = txt(detail, "", 16, C.text, FONTB, nil, {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = 1,
    })
    local dDesc = txt(detail, "", 14, C.sub, FONT, nil, {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
        TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2,
    })
    local dPicker = addPicker(detail, 3)
    dPicker.frame.Visible = false
    local boxes, boxPlayer = {}, {}
    for i = 1, 5 do
        local b = round(new("TextBox", {
            BackgroundColor3 = C.item, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 38), Text = "",
            PlaceholderText = "", PlaceholderColor3 = C.sub, TextColor3 = C.text, Font = FONT, TextSize = 15,
            ClearTextOnFocus = false, TextXAlignment = LEFT, Visible = false, LayoutOrder = 10 + i, Parent = detail,
        }), 6)
        pad(b, 8, 8, 0, 0)
        boxes[i] = b
    end
    local function runCurrent()
        if not cur then return end
        local parts = {cur.main}
        for i = 1, #cur.args do
            local v = trim(boxes[i].Text)
            if v == "" and boxPlayer[i] then v = playerArg(sel.player) or "" end
            if v == "" and boxPlayer[i] then
                setStatus("Hãy chọn một người chơi trước", false)
                for _, P in ipairs(pickers) do P.flash() end
                return
            end
            if v ~= "" then parts[#parts + 1] = v end
        end
        run(table.concat(parts, " "))
    end
    local bRun = round(new("TextButton", {
        BackgroundColor3 = C.accent, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 42), Text = "Chạy lệnh",
        Font = FONTB, TextSize = 16, TextColor3 = Color3.new(1, 1, 1), LayoutOrder = 30, Parent = detail,
    }), 6)
    bRun.MouseButton1Click:Connect(runCurrent)
    local bBack = btnFace(detail, "Quay lại danh sách", 40)
    bBack.LayoutOrder = 31
    bBack.MouseButton1Click:Connect(function() setView("list") end)

    local function showDetail(e)
        cur = e
        dTitle.Text = T(e.usage)
        dDesc.Text = T(e.desc)
        local needP = false
        for i = 1, #boxes do
            local ph = e.args[i]
            boxes[i].Text = ""
            boxPlayer[i] = false
            if ph then
                boxes[i].Visible = true
                boxes[i].PlaceholderText = T(ph)
                if isPlayerArg(ph) then
                    needP = true
                    boxPlayer[i] = true
                    boxes[i].Text = playerArg(sel.player) or ""
                end
            else
                boxes[i].Visible = false
            end
        end
        dPicker.frame.Visible = needP
        setView("detail")
        detail.CanvasPosition = Vector2.new(0, 0)
    end
    sel.listeners[#sel.listeners + 1] = function()
        if not (cur and view == "detail") then return end
        for i = 1, #boxes do
            if boxPlayer[i] then boxes[i].Text = playerArg(sel.player) or "" end
        end
    end

    -- ---- danh sách lệnh ----
    local curGroup = nil          -- nil = tất cả, số = nhóm, HIDDEN_ID = lệnh ẩn
    local shown = CFG.maxResults
    local built = false

    local function groupName(id)
        if id ~= nil then
            for _, g in ipairs(groups or {}) do
                if g.id == id then return g.name end
            end
        end
        return "Tất cả lệnh"
    end
    local function paintGroupBtn()
        groupBtn.Text = T("Nhóm: " .. groupName(curGroup))
    end
    local function clearKids(c)
        for _, ch in ipairs(c:GetChildren()) do
            if ch:IsA("GuiObject") then ch:Destroy() end
        end
    end

    -- hàng lệnh: lệnh không tham số bấm là chạy; có tham số thì mở form
    local function makeRow(e)
        local direct = (#e.args == 0)
        local label = direct and "Chạy" or "Nhập"
        local base = direct and (e.confirm and C.warn or C.accentDim) or C.line
        local b = round(new("TextButton", {
            BackgroundColor3 = C.item, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 46), Text = "",
            LayoutOrder = nextOrder(list), Parent = list,
        }), 6)
        txt(b, e.usage, 15, C.text, FONTB, nil, {
            Position = UDim2.new(0, 10, 0, 4), Size = UDim2.new(1, -82, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd,
        })
        txt(b, e.desc, 13, C.sub, FONT, nil, {
            Position = UDim2.new(0, 10, 0, 24), Size = UDim2.new(1, -82, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd,
        })
        local pill = round(new("TextLabel", {
            BackgroundColor3 = base, BorderSizePixel = 0, Text = label, Font = FONTB, TextSize = 13,
            TextColor3 = C.text, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0),
            Size = UDim2.new(0, 58, 0, 28), Parent = b,
        }), 6)
        local armed, token = false, 0
        local function restore()
            pill.Text = T(label)
            pill.BackgroundColor3 = base
        end
        b.MouseButton1Click:Connect(function()
            if not direct then
                showDetail(e)
                return
            end
            token = token + 1
            local my = token
            if e.confirm and not armed then
                armed = true
                pill.Text = T("Bấm lại")
                pill.BackgroundColor3 = C.bad
                task.delay(3, function()
                    if armed and my == token then
                        armed = false
                        restore()
                    end
                end)
                return
            end
            armed = false
            local ok = run(e.main)
            pill.Text = T(ok and "Đã chạy" or "Lỗi")
            pill.BackgroundColor3 = ok and C.on or C.bad
            task.delay(1.2, function()
                if my == token then restore() end
            end)
        end)
    end

    -- lọc theo nhóm và từ khóa; có từ khóa thì xếp: tên lệnh bắt đầu bằng từ khóa, tên khác, tên chứa, mô tả chứa
    local function matches(q)
        local all = ensureEntries()
        local out = {}
        for _, e in ipairs(all) do
            if curGroup == nil or e.group == curGroup then
                if q == "" then
                    out[#out + 1] = {e = e, s = 0}
                else
                    local s
                    if e.main:lower():sub(1, #q) == q then
                        s = 0
                    else
                        for _, a in ipairs(e.aliases) do
                            if a:lower():sub(1, #q) == q then
                                s = 1
                                break
                            end
                        end
                        if not s and e.search:find(q, 1, true) then
                            s = e.names:find(q, 1, true) and 2 or 3
                        end
                    end
                    if s then out[#out + 1] = {e = e, s = s} end
                end
            end
        end
        if q ~= "" then
            table.sort(out, function(a, b)
                if a.s ~= b.s then return a.s < b.s end
                return a.e.index < b.e.index
            end)
        end
        return out
    end

    local function note_(parent, text)
        txt(parent, text, 14, C.sub, FONT, nil, {
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
            TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = nextOrder(parent),
        })
    end

    local renderList
    renderList = function()
        clearKids(list)
        order[list] = 0
        local all = ensureEntries()
        paintGroupBtn()
        if #all == 0 then
            built = false
            note_(list, "Chưa đọc được danh sách lệnh (IY chưa sẵn sàng). Đợi IY tải xong rồi mở lại tab này.")
            return
        end
        built = true
        local q = trim(search.Text):lower()
        local res = matches(q)
        if #res == 0 then
            note_(list, "Không có lệnh nào khớp.")
            return
        end
        local lastGroup
        for i, r in ipairs(res) do
            if i > shown then break end
            local e = r.e
            if q == "" and curGroup == nil and e.group ~= lastGroup then
                lastGroup = e.group
                txt(list, groupName(e.group), 15, C.accent, FONTB, nil, {
                    Size = UDim2.new(1, 0, 0, 26), LayoutOrder = nextOrder(list),
                })
            end
            makeRow(e)
        end
        if #res > shown then
            local mb = btnFace(list, "Hiện thêm (còn " .. (#res - shown) .. ")", 40)
            mb.LayoutOrder = nextOrder(list)
            mb.MouseButton1Click:Connect(function()
                shown = shown + CFG.maxResults
                renderList()
            end)
        end
    end

    -- ---- chọn nhóm ----
    local function renderGroups()
        clearKids(glist)
        order[glist] = 0
        local all, gs = ensureEntries()
        local function item(label, count, id)
            local b = round(new("TextButton", {
                BackgroundColor3 = (curGroup == id) and C.accentDim or C.item, BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 44), Text = "", LayoutOrder = nextOrder(glist), Parent = glist,
            }), 6)
            txt(b, label, 15, C.text, FONTB, nil, {
                Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(1, -80, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd,
            })
            txt(b, tostring(count), 14, C.sub, FONT, RIGHT, {
                Position = UDim2.new(1, -64, 0, 0), Size = UDim2.new(0, 52, 1, 0),
            })
            b.MouseButton1Click:Connect(function()
                curGroup = id
                shown = CFG.maxResults
                setView("list")
                renderList()
                list.CanvasPosition = Vector2.new(0, 0)
            end)
        end
        item("Tất cả lệnh", #all, nil)
        for _, g in ipairs(gs) do item(g.name, #g.list, g.id) end
    end

    groupBtn.MouseButton1Click:Connect(function()
        if view == "groups" then
            setView("list")
        else
            renderGroups()
            setView("groups")
        end
    end)

    local token = 0
    search:GetPropertyChangedSignal("Text"):Connect(function()
        token = token + 1
        local my = token
        task.delay(0.25, function()
            if my ~= token then return end
            shown = CFG.maxResults
            if view == "groups" then setView("list") end
            if view == "list" then
                renderList()
                list.CanvasPosition = Vector2.new(0, 0)
            end
        end)
    end)

    paintGroupBtn()
    return function()
        if view == "list" and not built then renderList() end
    end
end

-- ===================================================================
--  Nút "Tắt tất cả", tải IY
-- ===================================================================
local function allOff()
    for _, t in ipairs(toggleList) do
        if t.state and t.offCmd then
            run(t.offCmd)
            t.set(false)
        end
    end
    run("breakloops")
    return true
end

local function loadIY()
    if iyExec() then
        setStatus("Infinite Yield đã chạy rồi", true)
        setIY("ready")
        return true
    end
    setStatus("Đang tải Infinite Yield...", true)
    task.spawn(function()
        genv.IY_LOADED = nil
        local ok, err = pcall(function() loadstring(game:HttpGet(CFG.iyUrl, true))() end)
        if not ok then setStatus("Không tải được IY: " .. tostring(err), false) end
        setIY(iyExec() and "ready" or "missing")
    end)
    return true
end

-- ===================================================================
--  Nội dung các tab
-- ===================================================================
local function tabMove(P)
    section(P, "Bay")
    addToggle(P, "Bay (fly)", "fly", "unfly")
    addSlider(P, "Tốc độ bay", 1, 300, 20, 1, function(v) return "flyspeed " .. fmt(v) end)
    addToggle(P, "Bay CFrame (cfly, dùng được trên mobile)", "cframefly", "uncframefly")
    addSlider(P, "Tốc độ cfly", 1, 300, 50, 1, function(v) return "cframeflyspeed " .. fmt(v) end)
    addToggle(P, "Bay bằng xe (vfly)", "vehiclefly", "unvehiclefly")

    section(P, "Va chạm và nhảy")
    addToggle(P, "Xuyên tường (noclip)", "noclip", "clip")
    addToggle(P, "Nhảy vô hạn", "infjump", "uninfjump")
    addToggle(P, "Nhảy bay (giữ phím nhảy)", "flyjump", "unflyjump")
    addToggle(P, "Nhảy liên tục (bunnyhop)", "bunnyhop", "unbunnyhop")
    addToggle(P, "Tự nhảy khi gặp vật cản", "autojump", "unautojump")
    addToggle(P, "Vượt tường khi chạm (walltp)", "walltp", "nowalltp")
    addToggle(P, "Chống rơi xuống hố", "antivoid", "unantivoid")
    addToggle(P, "Nổi trên không (float)", "float", "unfloat")
    addToggle(P, "Bơi trên không", "swim", "unswim")

    section(P, "Tốc độ và vật lý")
    local ws, wsLoop
    ws = addSlider(P, "Tốc độ chạy", 0, 300, 16, 1, function(v)
        if wsLoop and wsLoop.state then return "loopspeed " .. fmt(v) end
        return "speed " .. fmt(v)
    end)
    wsLoop = addToggle(P, "Giữ tốc độ (chống game đặt lại)", function() return "loopspeed " .. fmt(ws.value) end, "unloopspeed")
    local jp, jpLoop
    jp = addSlider(P, "Sức nhảy", 0, 500, 50, 1, function(v)
        if jpLoop and jpLoop.state then return "loopjumppower " .. fmt(v) end
        return "jumppower " .. fmt(v)
    end)
    jpLoop = addToggle(P, "Giữ sức nhảy (chống game đặt lại)", function() return "loopjumppower " .. fmt(jp.value) end, "unloopjumppower")
    addSlider(P, "Trọng lực", 0, 400, 196, 1, function(v) return "gravity " .. fmt(v) end)
    addSlider(P, "Độ cao hông (hipheight)", 0, 50, 2, 0.5, function(v) return "hipheight " .. fmt(v) end)
    addToggle(P, "Xoay người", "spin", "unspin")
    local g = addGrid(P)
    gridBtn(g, "Trọng lực mặc định", "gravity 196.2")
    gridBtn(g, "Nhảy", "jump")
    gridBtn(g, "Ngồi", "sit")
    gridBtn(g, "Nằm", "lay")
    gridBtn(g, "Neo người lại", "anchor")
    gridBtn(g, "Thả neo", "unanchor")
    gridBtn(g, "Dừng chuyển động", "breakvelocity")
end

local function tabChar(P)
    section(P, "Trạng thái")
    addToggle(P, "Tàng hình", "invisible", "visible")
    addToggle(P, "Ngồi mà vẫn đi được", "sitwalk", "unsitwalk")
    addToggle(P, "Không bị ngồi", "nosit", "unnosit")
    addToggle(P, "Tê liệt (PlatformStand)", "platformstand", "unplatformstand")
    addToggle(P, "Tắt animation", "noanim", "reanim")
    addToggle(P, "Nhảy múa", "dance", "undance")
    addToggle(P, "Ẩn đầu", "nohead", "rehead")
    local g = addGrid(P)
    gridBtn(g, "Bất tử (god)", "god", {latch = true})
    gridBtn(g, "Chống AFK", "antiidle", {latch = true})

    section(P, "Hồi sinh")
    g = addGrid(P)
    gridBtn(g, "Reset", "reset")
    gridBtn(g, "Respawn", "respawn")
    gridBtn(g, "Hồi sinh tại chỗ", "refresh")
    gridBtn(g, "Dừng animation", "stopanimations")

    section(P, "Ngoại hình")
    g = addGrid(P)
    gridBtn(g, "Bỏ mặt", "noface")
    gridBtn(g, "Bỏ mũ", "nohats")
    gridBtn(g, "Cởi đồ", "naked")
    gridBtn(g, "Bỏ tay", "noarms")
    gridBtn(g, "Bỏ chân", "nolegs")
    gridBtn(g, "Đầu vuông", "blockhead")
end

local function tabVisual(P)
    section(P, "ESP")
    addToggle(P, "ESP người chơi", "esp", "unesp")
    addToggle(P, "ESP theo đội (xanh/đỏ)", "espteam", "unesp")
    addToggle(P, "Chams (không chữ)", "chams", "unchams")
    addToggle(P, "X-ray (nhìn xuyên vật thể)", "xray", "unxray")

    section(P, "Ánh sáng")
    addToggle(P, "Fullbright", "fullbright", "unfullbright")
    addToggle(P, "Fullbright liên tục", "loopfullbright", "unloopfullbright")
    addToggle(P, "Đèn quanh nhân vật", "light", "nolight")
    addToggle(P, "Bóng đổ toàn cục", "globalshadows", "unglobalshadows")
    addSlider(P, "Giờ trong ngày", 0, 24, 14, 0.5, function(v) return "time " .. fmt(v) end)
    addSlider(P, "Độ sáng", 0, 10, 1, 0.1, function(v) return "brightness " .. fmt(v) end)
    local g = addGrid(P)
    gridBtn(g, "Ban ngày", "day")
    gridBtn(g, "Ban đêm", "night")
    gridBtn(g, "Xóa sương mù", "nofog")
    gridBtn(g, "Khôi phục ánh sáng", "restorelighting")

    section(P, "Camera")
    addSlider(P, "Góc nhìn (FOV)", 1, 120, 70, 1, function(v) return "fov " .. fmt(v) end)
    addSlider(P, "Zoom tối đa", 1, 1000, 128, 1, function(v) return "maxzoom " .. fmt(v) end)
    addToggle(P, "Camera tự do (freecam)", "freecam", "unfreecam")
    addSlider(P, "Tốc độ camera tự do", 0.1, 10, 1, 0.1, function(v) return "freecamspeed " .. fmt(v) end)
    g = addGrid(P)
    gridBtn(g, "Góc nhìn thứ nhất", "firstp")
    gridBtn(g, "Góc nhìn thứ ba", "thirdp")
    gridBtn(g, "Camera xuyên tường", "noclipcam", {latch = true})
    gridBtn(g, "Sửa camera", "fixcam")
end

local function tabPlayers(P)
    note(P, "Bấm ô bên dưới để mở danh sách và chọn người chơi, rồi bấm nút chức năng. Không cần gõ tên.")
    addPicker(P)
    section(P, "Đi tới / theo dõi")
    local g = addGrid(P)
    gridBtn(g, "Dịch chuyển tới", "goto {p}")
    gridBtn(g, "Tween tới (êm)", "tweengoto {p}")
    gridBtn(g, "Xem (spectate)", "view {p}")
    gridBtn(g, "Thôi xem", "unview")
    gridBtn(g, "Đi theo", "follow {p}")
    gridBtn(g, "Dừng đi theo", "unfollow")
    gridBtn(g, "Quay quanh", "orbit {p}")
    gridBtn(g, "Dừng quay", "unorbit")
    gridBtn(g, "Nhìn về phía họ", "lookat {p}")
    gridBtn(g, "Camera tự do tới họ", "freecamgoto {p}")
    gridBtn(g, "Nhìn chằm chằm", "stareat {p}")
    gridBtn(g, "Thôi nhìn chằm chằm", "unstareat {p}")

    section(P, "Đánh dấu")
    g = addGrid(P)
    gridBtn(g, "ESP riêng người này", "locate {p}")
    gridBtn(g, "Tắt ESP người này", "unlocate {p}")

    section(P, "Thông tin")
    g = addGrid(P)
    gridBtn(g, "Xem hồ sơ (inspect)", "inspect {p}")
    gridBtn(g, "Tuổi tài khoản", "age {p}")
    gridBtn(g, "Ngày tham gia", "joindate {p}")
    gridBtn(g, "Xem User ID", "userid {p}")
    gridBtn(g, "Chép tên đăng nhập", "copyname {p}")
    gridBtn(g, "Chép User ID", "copyuserid {p}")
    gridBtn(g, "Chép tọa độ", "copyposition {p}")
    gridBtn(g, "Xem balo", "viewbackpack {p}")
    gridBtn(g, "Chép animation", "copyanimation {p}")

    section(P, "Âm thanh")
    g = addGrid(P)
    gridBtn(g, "Tắt mic họ", "mutevc {p}")
    gridBtn(g, "Bật mic họ", "unmutevc {p}")
end

local function tabTeleport(P)
    note(P, "Chọn người chơi để dịch chuyển tới. Điểm mốc lưu vị trí hiện tại của bạn để quay lại sau.")
    addPicker(P)
    local g = addGrid(P)
    gridBtn(g, "Dịch chuyển tới họ", "goto {p}")
    gridBtn(g, "Tween tới họ (êm)", "tweengoto {p}")

    section(P, "Điểm mốc")
    buildWaypoints(P)
    addToggle(P, "Hiện điểm mốc trong game", "showwaypoints", "hidewaypoints")

    section(P, "Khác")
    g = addGrid(P)
    gridBtn(g, "Về chỗ vừa chết", "flashback")
    gridBtn(g, "Tới vị trí camera", "gotocamera")
    gridBtn(g, "Công cụ dịch chuyển", "teleporttool")
    gridBtn(g, "Công cụ tween", "tweentptool")
    gridBtn(g, "Đặt điểm hồi sinh", "spawnpoint")
    gridBtn(g, "Bỏ điểm hồi sinh", "nospawnpoint")
end

local function tabTools(P)
    section(P, "Vật phẩm")
    addToggle(P, "Tự nhặt tool bị rơi", "grabtools", "ungrabtools")
    local g = addGrid(P)
    gridBtn(g, "Cầm hết tool", "equiptools")
    gridBtn(g, "Bỏ cầm hết tool", "unequiptools")
    gridBtn(g, "Thả hết tool", "droptools")
    gridBtn(g, "Cho phép thả tool", "droppabletools")
    gridBtn(g, "Xóa hết tool", "notools", {confirm = true})
    gridBtn(g, "Xóa tool đang cầm", "deleteselectedtool")

    section(P, "Tương tác với thế giới")
    addToggle(P, "Prompt tức thì (bỏ thời gian giữ)", "instantproximityprompts", "uninstantproximityprompts")
    addToggle(P, "Hiện part vô hình", "invisibleparts", "uninvisibleparts")
    g = addGrid(P)
    gridBtn(g, "Bấm mọi ClickDetector", "fireclickdetectors")
    gridBtn(g, "Bấm mọi Prompt", "fireproximityprompts")
    gridBtn(g, "Chạm mọi TouchInterest", "firetouchinterests")
    gridBtn(g, "Bỏ giới hạn tầm Prompt", "noproximitypromptlimits")
    gridBtn(g, "Bỏ giới hạn tầm Click", "noclickdetectorlimits")

    section(P, "Công cụ lập trình")
    note(P, "Các nút này tải mã bên ngoài (GitHub/GitLab) khi bấm lần đầu.")
    g = addGrid(P)
    gridBtn(g, "Dex Explorer", "explorer")
    gridBtn(g, "Remote Spy (Cobalt)", "remotespy")
    gridBtn(g, "Simple Spy", "simplespy")
    gridBtn(g, "Console", "console")
    gridBtn(g, "Bảng log", "logs")
    gridBtn(g, "Công cụ xây (btools)", "btools")
end

local function tabSystem(P)
    section(P, "Máy chủ")
    local g = addGrid(P)
    gridBtn(g, "Vào lại (rejoin)", "rejoin", {confirm = true})
    gridBtn(g, "Đổi server", "serverhop", {confirm = true})
    gridBtn(g, "Chép JobId", "jobid")
    gridBtn(g, "Xem JobId", "notifyjobid")
    gridBtn(g, "Thông tin server", "serverinfo")
    gridBtn(g, "Hủy dịch chuyển", "canceltp")
    gridBtn(g, "Chống kick", "antikick", {latch = true})
    gridBtn(g, "Chống bị dịch chuyển", "antiteleport", {latch = true})
    gridBtn(g, "Tự vào lại khi bị kick", "autorejoin", {latch = true})
    gridBtn(g, "Thoát game", "exit", {confirm = true})

    section(P, "Hiệu năng và âm thanh")
    addToggle(P, "Giảm đồ họa (antilag)", "antilag", "unantilag")
    addToggle(P, "Tắt render 3D (đỡ nóng máy)", "norender", "render")
    addSlider(P, "Giới hạn FPS", 5, 360, 60, 5, function(v) return "setfpscap " .. fmt(v) end)
    addSlider(P, "Âm lượng game", 0, 10, 5, 1, function(v) return "volume " .. fmt(v) end)
    g = addGrid(P)
    gridBtn(g, "Bỏ giới hạn FPS", "removefpscap")

    section(P, "Giao diện game")
    addToggle(P, "Ẩn GUI của game", "hideguis", "unhideguis")
    addToggle(P, "Hiện GUI đang bị ẩn", "showguis", "unshowguis")
    addToggle(P, "Chặn bảng mua hàng", "noprompts", "showprompts")
    g = addGrid(P)
    gridBtn(g, "Xóa hộp báo lỗi", "clearerror")
    gridBtn(g, "Chặn quảng cáo", "removeads", {latch = true})
    gridBtn(g, "Log chat", "chatlogs")
    gridBtn(g, "Log người vào", "joinlogs")

    section(P, "Infinite Yield")
    addToggle(P, "Ẩn giao diện IY", "hideiy", "showiy")
    g = addGrid(P)
    gridBtn(g, "Dừng mọi vòng lặp", "breakloops")
    gridBtn(g, "Tải IY (nếu chưa có)", loadIY)

    section(P, "Bảng điều khiển này")
    addSlider(P, "Cỡ bảng", 0.5, 1.5, CFG.scale, 0.05, function(v)
        curScale = fit * v
        uiscale.Scale = curScale
        keepOnScreen(holder, W * curScale)
    end)
    g = addGrid(P)
    gridBtn(g, "Tắt tất cả công tắc", allOff)
    gridBtn(g, "Đóng bảng hẳn", destroy, {confirm = true})
    note(P, "Mở lại/ẩn bảng: nút Menu hoặc phím " .. tostring(CFG.toggleKey) .. ".")
end

-- ===================================================================
--  Lắp ráp
-- ===================================================================
local tabDefs = {
    {"move",   "Di chuyển", tabMove},
    {"char",   "Nhân vật",  tabChar},
    {"visual", "Hiển thị",  tabVisual},
    {"plr",    "Người chơi", tabPlayers},
    {"tp",     "Dịch chuyển", tabTeleport},
    {"tools",  "Công cụ",   tabTools},
    {"sys",    "Hệ thống",  tabSystem},
}
for _, d in ipairs(tabDefs) do
    local page = addTab(d[1], d[2])
    local ok, err = pcall(d[3], page)
    if not ok then warn("[IY Panel] lỗi tab " .. d[1] .. ": " .. tostring(err)) end
end
do
    local onShow
    local page = addTab("cmds", "Tất cả lệnh", true, function() if onShow then onShow() end end)
    local ok, res = pcall(buildBrowser, page)
    if ok then onShow = res else warn("[IY Panel] lỗi tab lệnh: " .. tostring(res)) end
end

api.Run = run
api.Destroy = destroy
api.Show = function() holder.Visible = true end
api.Hide = function() holder.Visible = false end
api.Toggle = toggleVisible
genv.IYPanel = api

selectTab("move")
setIY(iyExec() and "ready" or "loading")

task.spawn(function()
    if not iyExec() and CFG.autoLoadIY then
        local ok, err = pcall(function() loadstring(game:HttpGet(CFG.iyUrl, true))() end)
        if not ok then setStatus("Không tải được IY: " .. tostring(err), false) end
    end
    local t0 = os.clock()
    while not iyExec() and os.clock() - t0 < CFG.waitIY do task.wait(0.25) end
    if iyExec() then
        setIY("ready")
    else
        setIY("missing")
        if genv.IY_LOADED then
            setStatus("IY đang chạy ở môi trường khác nên bảng không gọi được. Vào tab Hệ thống > Tải IY để mở bản IY riêng.", false)
        end
    end
end)
