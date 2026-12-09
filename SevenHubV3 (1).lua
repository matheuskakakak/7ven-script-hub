-- 7VEN AIM | Aimbot + ESP para jogos de tiro PvP (preto e vermelho, leve, com senha)
-- Créditos: kikobots | Discord: https://discord.gg/hC9sUpvfB
-- Funciona como LocalScript ou via loadstring(game:HttpGet("LINK_RAW"))()

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local VirtualInputManager = nil
pcall(function() VirtualInputManager = game:GetService("VirtualInputManager") end)

local meuJogador = Players.LocalPlayer
local playerGui = meuJogador:WaitForChild("PlayerGui")

------------------------------------------------------------
-- CONFIG
------------------------------------------------------------
local SENHA = "0102"
local NOME_HUB = "7VEN AIM"
local DEV = "kikobots"
local DISCORD = "https://discord.gg/hC9sUpvfB"
local LOGO_ARQUIVO = "7ven_logo_v2.jpg"
local LOGO_URLS = {
	"https://cdn.discordapp.com/attachments/1578497053082910913/1579994120577880164/5bf50bb3a4f5c32110098a356eed3019.jpg?ex=6b19dbb1&is=6b188a31&hm=f6e2b6766043e7adae46d69d74b3f11d6e40bc35afff3dcf45b40c638362fab3&",
	"https://raw.githubusercontent.com/matheuskakakak/Script/main/logo.jpg", -- reserva (o link do Discord expira)
}
local LARG, ALT = 480, 300

local ACENTO = Color3.fromRGB(230, 30, 40)
local ACENTO_ESC = Color3.fromRGB(105, 8, 14)
local FUNDO = Color3.fromRGB(10, 8, 10)
local LINHA_BG = Color3.fromRGB(24, 18, 21)
local BORDA = Color3.fromRGB(62, 34, 38)
local TRILHO_OFF = Color3.fromRGB(40, 32, 35)
local TEXTO = Color3.fromRGB(245, 240, 240)
local MUTE = Color3.fromRGB(165, 152, 155)
local VERDE = Color3.fromRGB(80, 225, 125)
local AMARELO = Color3.fromRGB(255, 215, 60)

-- fecha a versão anterior se rodar duas vezes
local ambiente = (getgenv and getgenv()) or _G
if ambiente.SEVEN_AIM_UNLOAD then pcall(ambiente.SEVEN_AIM_UNLOAD) end

------------------------------------------------------------
-- BASE
------------------------------------------------------------
local ativo = true
local ligacoes, aoDescarregar = {}, {}

local function conectar(sinal, fn)
	local c = sinal:Connect(fn)
	table.insert(ligacoes, c)
	return c
end

local function arredondar(obj, raio)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, raio)
	c.Parent = obj
end

local function borda(obj, cor, transp, esp)
	local s = Instance.new("UIStroke")
	s.Color = cor
	s.Thickness = esp or 1
	s.Transparency = transp or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = obj
	return s
end

local function texto(pai, txt, tam, cor, bold, centro)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, 1, 0)
	t.Text = txt
	t.TextSize = tam
	t.TextColor3 = cor
	t.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
	t.TextXAlignment = centro and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
	t.Parent = pai
	return t
end

local bloqueioArrasto = false
local function arrastar(alca, alvo, aoTocar)
	alca.Active = true
	local arrastando, inicio, posInicial, moveu = false, nil, nil, false
	alca.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			arrastando, moveu = true, false
			inicio = input.Position
			posInicial = alvo.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					arrastando = false
					if not moveu and aoTocar then aoTocar() end
				end
			end)
		end
	end)
	conectar(UserInputService.InputChanged, function(input)
		if arrastando and (input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - inicio
			if d.Magnitude > 6 then moveu = true end
			if moveu and not bloqueioArrasto then
				alvo.Position = UDim2.new(
					posInicial.X.Scale, posInicial.X.Offset + d.X,
					posInicial.Y.Scale, posInicial.Y.Offset + d.Y
				)
			end
		end
	end)
end

local function nomeAleatorio()
	return HttpService:GenerateGUID(false):gsub("-", ""):sub(1, 14)
end

local function paiGui()
	return (gethui and gethui()) or playerGui
end

local gui = Instance.new("ScreenGui")
gui.Name = nomeAleatorio()
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = paiGui()

-- camada do ESP / círculo do FOV (fica atrás do menu)
local overlay = Instance.new("ScreenGui")
overlay.Name = nomeAleatorio()
overlay.ResetOnSpawn = false
overlay.IgnoreGuiInset = true
overlay.DisplayOrder = 0
overlay.Parent = paiGui()

local function descarregar()
	ativo = false
	for _, c in ipairs(ligacoes) do pcall(function() c:Disconnect() end) end
	pcall(function() RunService:UnbindFromRenderStep("7VEN_AIM_LOOP") end)
	pcall(function() RunService:UnbindFromRenderStep("7VEN_ESP_LOOP") end)
	for _, f in ipairs(aoDescarregar) do pcall(f) end
	pcall(function() gui:Destroy() end)
	pcall(function() overlay:Destroy() end)
end
ambiente.SEVEN_AIM_UNLOAD = descarregar

-- logo: baixa do GitHub uma vez e guarda na pasta do executor
local function imagemValida(d)
	if type(d) ~= "string" or #d < 100 then return false end
	local jpg = d:byte(1) == 0xFF and d:byte(2) == 0xD8
	local png = d:sub(2, 4) == "PNG"
	return jpg or png
end

-- baixa uma vez e guarda na pasta do executor (depois funciona mesmo se o link cair)
local logoId, logoFila, logoBaixando = nil, {}, false
local function carregarLogo(aplicar)
	if logoId then aplicar(logoId) return end
	table.insert(logoFila, aplicar)
	if logoBaixando then return end
	logoBaixando = true
	task.spawn(function()
		if not (getcustomasset and isfile and writefile) then return end
		local ok, id = pcall(function()
			if not isfile(LOGO_ARQUIVO) then
				local baixou = false
				for _, url in ipairs(LOGO_URLS) do
					local okGet, dados = pcall(function() return game:HttpGet(url) end)
					if okGet and imagemValida(dados) then
						writefile(LOGO_ARQUIVO, dados)
						baixou = true
						break
					end
				end
				if not baixou then error("logo indisponível") end
			end
			return getcustomasset(LOGO_ARQUIVO)
		end)
		logoBaixando = false
		if ok and id then
			logoId = id
			for _, f in ipairs(logoFila) do pcall(f, id) end
			logoFila = {}
		end
	end)
end

------------------------------------------------------------
-- HUB (só é montado depois da senha)
------------------------------------------------------------
local function iniciarHub()
	local S = {
		-- aimbot
		aim = false, modo = 1, botaoTela = true, metodo = 1, parte = 1, prioridade = 1,
		fov = 140, mostrarFov = true, forca = 100, dist = math.huge, predicao = 0,
		paredes = true, travar = true, ignorarTime = false, ignorarFF = true,
		trigger = false, triggerDelay = 60, soComArma = true,
		-- esp
		espCham = false, espCaixa = false, espVida = false, espNome = false, espLinha = false, espEsq = false,
		linhaOrigem = 1, espDist = math.huge, espIgnorarTime = false, corTime = false, destacarAlvo = true,
		-- bypass (discrição)
		humanizar = false, intensidade = 5, tremor = 3, atraso = 120, erro = 8, maxGiro = 6,
	}
	local M = { fps = 60, alvo = nil, hold = false }

	local function meuRoot()
		local c = meuJogador.Character
		return c and c:FindFirstChild("HumanoidRootPart")
	end
	local function mesmoTime(plr)
		local t = meuJogador.Team
		return t ~= nil and plr.Team == t
	end
	local function copiarTexto(t)
		local c = setclipboard or toclipboard
		if c then pcall(c, t) return true end
		return false
	end

	----------------------------------------------------------
	-- JANELA
	----------------------------------------------------------
	local janela = Instance.new("Frame")
	janela.AnchorPoint = Vector2.new(0.5, 0.5)
	janela.Position = UDim2.fromScale(0.5, 0.5)
	janela.Size = UDim2.fromOffset(LARG, ALT)
	janela.BackgroundColor3 = Color3.new(1, 1, 1)
	janela.BackgroundTransparency = 0.08
	janela.BorderSizePixel = 0
	janela.Parent = gui
	arredondar(janela, 12)
	borda(janela, ACENTO, 0.3, 1.5)
	arrastar(janela, janela)

	-- foto de fundo do painel (fica por baixo de tudo)
	local fundoImg = Instance.new("ImageLabel")
	fundoImg.Size = UDim2.new(1, 0, 1, 0)
	fundoImg.BackgroundTransparency = 1
	fundoImg.ImageTransparency = 0.72
	fundoImg.ScaleType = Enum.ScaleType.Crop
	fundoImg.Visible = false
	fundoImg.ZIndex = 0
	fundoImg.Parent = janela
	arredondar(fundoImg, 12)
	carregarLogo(function(id)
		if fundoImg.Parent then
			fundoImg.Image = id
			fundoImg.Visible = true
		end
	end)

	local escalaUI = Instance.new("UIScale")
	escalaUI.Parent = janela
	local function ajustarEscala()
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(800, 400)
		escalaUI.Scale = math.clamp(math.min((vp.X - 20) / LARG, (vp.Y - 20) / ALT), 0.45, 1)
	end
	ajustarEscala()
	if workspace.CurrentCamera then
		conectar(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), ajustarEscala)
	end

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, FUNDO),
		ColorSequenceKeypoint.new(0.45, FUNDO),
		ColorSequenceKeypoint.new(1, ACENTO_ESC),
	})
	grad.Parent = janela

	local barra = Instance.new("Frame")
	barra.Size = UDim2.new(1, 0, 0, 40)
	barra.BackgroundTransparency = 1
	barra.Parent = janela
	arrastar(barra, janela)

	local logoMini = Instance.new("ImageLabel")
	logoMini.Size = UDim2.fromOffset(26, 26)
	logoMini.Position = UDim2.fromOffset(12, 7)
	logoMini.BackgroundTransparency = 1
	logoMini.Visible = false
	logoMini.Parent = barra

	local tituloTxt = texto(barra, "<b>" .. NOME_HUB .. "</b>  <font color=\"rgb(165,152,155)\">dev : " .. DEV .. "</font>", 15, TEXTO, false)
	tituloTxt.RichText = true
	tituloTxt.Position = UDim2.fromOffset(14, 0)
	tituloTxt.Size = UDim2.new(1, -110, 1, 0)

	local function botaoBarra(simbolo, desloc)
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(30, 30)
		b.Position = UDim2.new(1, desloc, 0, 5)
		b.BackgroundTransparency = 1
		b.Text = simbolo
		b.TextColor3 = TEXTO
		b.TextSize = 16
		b.Font = Enum.Font.GothamBold
		b.Parent = barra
		return b
	end
	local btnMin = botaoBarra("—", -70)
	local btnFechar = botaoBarra("✕", -38)

	local linhaTitulo = Instance.new("Frame")
	linhaTitulo.Size = UDim2.new(1, 0, 0, 1)
	linhaTitulo.Position = UDim2.fromOffset(0, 40)
	linhaTitulo.BorderSizePixel = 0
	linhaTitulo.BackgroundColor3 = ACENTO
	linhaTitulo.BackgroundTransparency = 0.45
	linhaTitulo.Parent = janela

	local corpo = Instance.new("Frame")
	corpo.Size = UDim2.new(1, 0, 1, -41)
	corpo.Position = UDim2.fromOffset(0, 41)
	corpo.BackgroundTransparency = 1
	corpo.Parent = janela

	local minimizado = false
	btnMin.MouseButton1Click:Connect(function()
		minimizado = not minimizado
		corpo.Visible = not minimizado
		linhaTitulo.Visible = not minimizado
		janela.Size = minimizado and UDim2.fromOffset(LARG, 41) or UDim2.fromOffset(LARG, ALT)
	end)
	btnFechar.MouseButton1Click:Connect(function() janela.Visible = false end)

	conectar(UserInputService.InputBegan, function(input, processado)
		if processado then return end
		if input.KeyCode == Enum.KeyCode.RightShift then
			janela.Visible = not janela.Visible
		elseif input.KeyCode == Enum.KeyCode.End then
			descarregar() -- tecla de pânico
		end
	end)

	-- barra lateral
	local lateral = Instance.new("Frame")
	lateral.Size = UDim2.new(0, 112, 1, -8)
	lateral.Position = UDim2.fromOffset(8, 4)
	lateral.BackgroundTransparency = 1
	lateral.Parent = corpo
	do
		local l = Instance.new("UIListLayout")
		l.Padding = UDim.new(0, 4)
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Parent = lateral
	end

	local conteudo = Instance.new("Frame")
	conteudo.Size = UDim2.new(1, -134, 1, -8)
	conteudo.Position = UDim2.fromOffset(126, 4)
	conteudo.BackgroundTransparency = 1
	conteudo.Parent = corpo

	----------------------------------------------------------
	-- COMPONENTES
	----------------------------------------------------------
	local ordens = {}
	local function proximo(pai)
		ordens[pai] = (ordens[pai] or 0) + 1
		return ordens[pai]
	end

	local function linha(pai, alt)
		local f = Instance.new("Frame")
		f.Size = UDim2.new(1, -8, 0, alt or 36)
		f.BackgroundColor3 = LINHA_BG
		f.BackgroundTransparency = 0.2
		f.BorderSizePixel = 0
		f.LayoutOrder = proximo(pai)
		f.Parent = pai
		arredondar(f, 8)
		borda(f, ACENTO, 0.65)
		return f
	end

	local function rotulo(f, txt, reservado)
		local l = texto(f, txt, 12, TEXTO, false)
		l.Position = UDim2.fromOffset(12, 0)
		l.Size = UDim2.new(1, -(reservado or 66), 1, 0)
		l.TextTruncate = Enum.TextTruncate.AtEnd
		return l
	end

	local function criarCabecalho(pai, txt)
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, -8, 0, 18)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBold
		l.TextSize = 10
		l.TextColor3 = ACENTO
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Text = txt
		l.LayoutOrder = proximo(pai)
		l.Parent = pai
		return l
	end

	local function criarInfo(pai, txt, alt)
		local f = linha(pai, alt or 36)
		local l = texto(f, txt, 11, MUTE, false)
		l.Position = UDim2.fromOffset(12, 0)
		l.Size = UDim2.new(1, -24, 1, 0)
		l.TextWrapped = true
		return function(t) l.Text = t end
	end

	local function criarToggle(pai, nome, aoMudar, inicial)
		local f = linha(pai, 36)
		rotulo(f, nome, 66)
		local trilho = Instance.new("Frame")
		trilho.Size = UDim2.fromOffset(38, 19)
		trilho.Position = UDim2.new(1, -48, 0.5, -9)
		trilho.BackgroundColor3 = TRILHO_OFF
		trilho.BorderSizePixel = 0
		trilho.Parent = f
		arredondar(trilho, 10)
		borda(trilho, BORDA, 0)
		local bolinha = Instance.new("Frame")
		bolinha.Size = UDim2.fromOffset(13, 13)
		bolinha.Position = UDim2.new(0, 3, 0.5, -6)
		bolinha.BackgroundColor3 = MUTE
		bolinha.BorderSizePixel = 0
		bolinha.Parent = trilho
		arredondar(bolinha, 7)
		local clique = Instance.new("TextButton")
		clique.Size = UDim2.new(1, 0, 1, 0)
		clique.BackgroundTransparency = 1
		clique.Text = ""
		clique.Parent = f

		local ligado = inicial == true
		local function pintar(animar)
			local alvoT = { BackgroundColor3 = ligado and ACENTO or TRILHO_OFF }
			local alvoB = {
				Position = ligado and UDim2.new(0, 22, 0.5, -6) or UDim2.new(0, 3, 0.5, -6),
				BackgroundColor3 = ligado and Color3.new(1, 1, 1) or MUTE,
			}
			if animar then
				local info = TweenInfo.new(0.15)
				TweenService:Create(trilho, info, alvoT):Play()
				TweenService:Create(bolinha, info, alvoB):Play()
			else
				for k, v in pairs(alvoT) do trilho[k] = v end
				for k, v in pairs(alvoB) do bolinha[k] = v end
			end
		end
		pintar(false)
		clique.MouseButton1Click:Connect(function()
			ligado = not ligado
			pintar(true)
			if aoMudar then aoMudar(ligado) end
		end)
		return f
	end

	local function criarSlider(pai, nome, minimo, maximo, inicial, sufixo, aoMudar)
		local f = linha(pai, 36)
		rotulo(f, nome, 200).Size = UDim2.fromOffset(104, 36)
		local valor = texto(f, "", 11, MUTE, false)
		valor.Position = UDim2.new(1, -52, 0, 0)
		valor.Size = UDim2.fromOffset(42, 36)
		valor.TextXAlignment = Enum.TextXAlignment.Right

		local area = Instance.new("Frame")
		area.Position = UDim2.fromOffset(114, 0)
		area.Size = UDim2.new(1, -172, 1, 0)
		area.BackgroundTransparency = 1
		area.Active = true
		area.Parent = f

		local trilho = Instance.new("Frame")
		trilho.Size = UDim2.new(1, 0, 0, 6)
		trilho.Position = UDim2.new(0, 0, 0.5, -3)
		trilho.BackgroundColor3 = TRILHO_OFF
		trilho.BorderSizePixel = 0
		trilho.Parent = area
		arredondar(trilho, 3)
		local preench = Instance.new("Frame")
		preench.BackgroundColor3 = ACENTO
		preench.BorderSizePixel = 0
		preench.Parent = trilho
		arredondar(preench, 3)
		local bola = Instance.new("Frame")
		bola.Size = UDim2.fromOffset(12, 12)
		bola.AnchorPoint = Vector2.new(0.5, 0.5)
		bola.BackgroundColor3 = Color3.new(1, 1, 1)
		bola.BorderSizePixel = 0
		bola.Parent = trilho
		arredondar(bola, 6)

		local function definir(v)
			v = math.clamp(math.floor(v + 0.5), minimo, maximo)
			local rel = (v - minimo) / (maximo - minimo)
			preench.Size = UDim2.new(rel, 0, 1, 0)
			bola.Position = UDim2.new(rel, 0, 0.5, 0)
			valor.Text = v .. sufixo
			if aoMudar then aoMudar(v) end
		end
		definir(inicial)

		local usando = false
		local function pelaPosicao(x)
			local rel = math.clamp((x - trilho.AbsolutePosition.X) / math.max(trilho.AbsoluteSize.X, 1), 0, 1)
			definir(minimo + rel * (maximo - minimo))
		end
		area.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch then
				usando = true
				bloqueioArrasto = true
				pai.ScrollingEnabled = false
				pelaPosicao(input.Position.X)
				input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End then
						usando = false
						bloqueioArrasto = false
						pai.ScrollingEnabled = true
					end
				end)
			end
		end)
		conectar(UserInputService.InputChanged, function(input)
			if usando and (input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch) then
				pelaPosicao(input.Position.X)
			end
		end)
		return f, definir
	end

	local function criarSeletor(pai, nome, opcoes, idx, aoMudar)
		local f = linha(pai, 36)
		rotulo(f, nome, 150)
		local caixa = Instance.new("TextButton")
		caixa.Size = UDim2.fromOffset(128, 24)
		caixa.Position = UDim2.new(1, -140, 0.5, -12)
		caixa.BackgroundColor3 = Color3.fromRGB(14, 10, 12)
		caixa.BackgroundTransparency = 0.2
		caixa.BorderSizePixel = 0
		caixa.AutoButtonColor = false
		caixa.Font = Enum.Font.Gotham
		caixa.TextSize = 11
		caixa.TextColor3 = TEXTO
		caixa.TextXAlignment = Enum.TextXAlignment.Left
		caixa.TextTruncate = Enum.TextTruncate.AtEnd
		caixa.Parent = f
		arredondar(caixa, 6)
		borda(caixa, ACENTO, 0.5)
		do
			local p = Instance.new("UIPadding")
			p.PaddingLeft = UDim.new(0, 8)
			p.PaddingRight = UDim.new(0, 18)
			p.Parent = caixa
		end
		local seta = texto(caixa, "▾", 12, MUTE, false)
		seta.Size = UDim2.new(1, 12, 1, 0)
		seta.Position = UDim2.fromOffset(-2, 0)
		seta.TextXAlignment = Enum.TextXAlignment.Right
		caixa.Text = opcoes[idx]
		caixa.MouseButton1Click:Connect(function()
			idx = idx % #opcoes + 1
			caixa.Text = opcoes[idx]
			if aoMudar then aoMudar(idx, opcoes[idx]) end
		end)
		return f
	end

	local function criarBotao(pai, nome, dica, aoClicar)
		local f = linha(pai, 36)
		rotulo(f, nome, 150)
		local d = texto(f, dica or "", 10, MUTE, false)
		d.Position = UDim2.new(1, -146, 0, 0)
		d.Size = UDim2.fromOffset(114, 36)
		d.TextXAlignment = Enum.TextXAlignment.Right
		d.TextTruncate = Enum.TextTruncate.AtEnd
		local seta = texto(f, "›", 20, MUTE, true, true)
		seta.Position = UDim2.new(1, -28, 0, -2)
		seta.Size = UDim2.fromOffset(20, 36)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, 0, 1, 0)
		b.BackgroundTransparency = 1
		b.Text = ""
		b.Parent = f
		b.MouseButton1Click:Connect(function()
			if aoClicar then aoClicar() end
		end)
		return f, function(t) d.Text = t end
	end

	----------------------------------------------------------
	-- ABAS
	----------------------------------------------------------
	local paginas, subs, abasInfo = {}, {}, {}
	local function status(nome, msg)
		if subs[nome] then subs[nome].Text = msg end
	end

	local function mostrarAba(nome)
		for n, info in pairs(abasInfo) do
			local on = (n == nome)
			info.frame.BackgroundTransparency = on and 0.45 or 1
			info.barra.Visible = on
			info.label.TextColor3 = on and TEXTO or MUTE
			info.icone.TextColor3 = on and ACENTO or MUTE
			paginas[n].Visible = on
		end
	end

	local contaAbas = 0
	local function novaPagina(nome, icone, subTxt)
		contaAbas = contaAbas + 1
		local f = Instance.new("TextButton")
		f.Size = UDim2.new(1, 0, 0, 34)
		f.BackgroundColor3 = ACENTO_ESC
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.AutoButtonColor = false
		f.Text = ""
		f.LayoutOrder = contaAbas
		f.Parent = lateral
		arredondar(f, 8)
		local barraSel = Instance.new("Frame")
		barraSel.Size = UDim2.new(0, 3, 1, -14)
		barraSel.Position = UDim2.fromOffset(0, 7)
		barraSel.BorderSizePixel = 0
		barraSel.BackgroundColor3 = ACENTO
		barraSel.Visible = false
		barraSel.Parent = f
		arredondar(barraSel, 2)
		local ic = texto(f, icone, 14, MUTE, true, true)
		ic.Position = UDim2.fromOffset(6, 0)
		ic.Size = UDim2.fromOffset(24, 34)
		local lb = texto(f, nome, 13, MUTE, false)
		lb.Position = UDim2.fromOffset(34, 0)
		lb.Size = UDim2.new(1, -36, 1, 0)
		abasInfo[nome] = { frame = f, barra = barraSel, label = lb, icone = ic }
		f.MouseButton1Click:Connect(function() mostrarAba(nome) end)

		local raizPag = Instance.new("Frame")
		raizPag.Size = UDim2.new(1, 0, 1, 0)
		raizPag.BackgroundTransparency = 1
		raizPag.Visible = false
		raizPag.Parent = conteudo
		paginas[nome] = raizPag

		local t = texto(raizPag, nome, 24, TEXTO, false)
		t.Size = UDim2.new(1, 0, 0, 30)
		t.Position = UDim2.fromOffset(4, 0)
		local sub = texto(raizPag, subTxt or "", 11, MUTE, false)
		sub.Position = UDim2.fromOffset(6, 30)
		sub.Size = UDim2.new(1, -8, 0, 16)
		sub.TextTruncate = Enum.TextTruncate.AtEnd
		subs[nome] = sub

		local lista = Instance.new("ScrollingFrame")
		lista.Position = UDim2.fromOffset(0, 52)
		lista.Size = UDim2.new(1, 0, 1, -52)
		lista.BackgroundTransparency = 1
		lista.BorderSizePixel = 0
		lista.ScrollBarThickness = 3
		lista.ScrollBarImageColor3 = ACENTO
		lista.CanvasSize = UDim2.new(0, 0, 0, 0)
		lista.AutomaticCanvasSize = Enum.AutomaticSize.Y
		lista.ScrollingDirection = Enum.ScrollingDirection.Y
		lista.Parent = raizPag
		local l = Instance.new("UIListLayout")
		l.Padding = UDim.new(0, 5)
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Parent = lista
		return lista
	end

	local FOV_MIN, FOV_MAX = 30, 800

	----------------------------------------------------------
	-- AIMBOT
	----------------------------------------------------------
	local circulo = Instance.new("Frame")
	circulo.AnchorPoint = Vector2.new(0.5, 0.5)
	circulo.BackgroundTransparency = 1
	circulo.BorderSizePixel = 0
	circulo.Visible = false
	circulo.Parent = overlay
	arredondar(circulo, 9999)
	local circuloBorda = borda(circulo, ACENTO, 0, 2)

	local PARTES = {
		"Head", "UpperTorso", "Torso", "HumanoidRootPart", "LeftUpperArm", "RightUpperArm",
		"LeftUpperLeg", "RightUpperLeg", "Left Arm", "Right Arm", "Left Leg", "Right Leg",
	}
	local paramsVis = RaycastParams.new()
	paramsVis.FilterType = Enum.RaycastFilterType.Exclude
	local paramsTrig = RaycastParams.new()
	paramsTrig.FilterType = Enum.RaycastFilterType.Exclude

	local function visivel(cam, parte, char)
		local meu = meuJogador.Character
		paramsVis.FilterDescendantsInstances = meu and { meu } or {}
		local origem = cam.CFrame.Position
		local r = workspace:Raycast(origem, parte.Position - origem, paramsVis)
		if not r then return true end
		local i = r.Instance
		return i:IsDescendantOf(char) or not i.CanCollide or i.Transparency > 0.8
	end

	local function parteDe(char, cam, centro)
		if S.parte == 1 then
			return char:FindFirstChild("Head")
		elseif S.parte == 2 then
			return char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart")
		end
		local melhor, md = nil, math.huge
		for _, n in ipairs(PARTES) do
			local p = char:FindFirstChild(n)
			if p then
				local v = cam:WorldToViewportPoint(p.Position)
				if v.Z > 0 then
					local d = (Vector2.new(v.X, v.Y) - centro).Magnitude
					if d < md then melhor, md = p, d end
				end
			end
		end
		return melhor
	end

	local function vivo(plr)
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return nil end
		if S.ignorarTime and mesmoTime(plr) then return nil end
		if S.ignorarFF and char:FindFirstChildOfClass("ForceField") then return nil end
		return char, hum
	end

	local function escolherAlvo(cam, centro)
		local meuR = meuRoot()
		local melhorPlr, melhorParte, melhorNota = nil, nil, math.huge
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= meuJogador then
				local char, hum = vivo(plr)
				if char then
					local parte = parteDe(char, cam, centro)
					if parte then
						local v = cam:WorldToViewportPoint(parte.Position)
						if v.Z > 0 then
							local distPx = (Vector2.new(v.X, v.Y) - centro).Magnitude
							local distStuds = meuR and (parte.Position - meuR.Position).Magnitude or 0
							if distPx <= S.fov and distStuds <= S.dist and (not S.paredes or visivel(cam, parte, char)) then
								local nota = S.prioridade == 1 and distPx or (S.prioridade == 2 and distStuds or hum.Health)
								if nota < melhorNota then
									melhorPlr, melhorParte, melhorNota = plr, parte, nota
								end
							end
						end
					end
				end
			end
		end
		return melhorPlr, melhorParte
	end

	local PAL_TIRO = { "shoot", "fire", "atirar", "tiro", "disparar" }
	local botaoTiro, ultBuscaTiro = nil, 0
	-- botão de tiro na tela (celular), se o jogo tiver um
	local function acharBotaoTiro()
		if botaoTiro and botaoTiro:IsDescendantOf(playerGui) and botaoTiro.Visible then return botaoTiro end
		botaoTiro = nil
		if tick() - ultBuscaTiro < 3 then return nil end
		ultBuscaTiro = tick()
		for _, d in ipairs(playerGui:GetDescendants()) do
			if (d:IsA("TextButton") or d:IsA("ImageButton")) and d.Visible
				and not d:IsDescendantOf(gui) and not d:IsDescendantOf(overlay) then
				local n = string.lower(d.Name .. " " .. (d:IsA("TextButton") and d.Text or ""))
				for _, p in ipairs(PAL_TIRO) do
					if string.find(n, p, 1, true) then
						botaoTiro = d
						return d
					end
				end
			end
		end
		return nil
	end

	local function clicar()
		local meu = meuJogador.Character
		local tool = meu and meu:FindFirstChildOfClass("Tool")
		local celular = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

		if celular then
			-- celular: ativa a arma direto e aperta o botão de tiro da tela, se achar
			if tool then pcall(function() tool:Activate() end) end
			local b = firesignal and acharBotaoTiro()
			if b then
				pcall(function() firesignal(b.MouseButton1Down) end)
				pcall(function() firesignal(b.Activated) end)
				pcall(function() firesignal(b.MouseButton1Click) end)
			elseif not tool and VirtualInputManager then
				pcall(function()
					local vp = workspace.CurrentCamera.ViewportSize
					VirtualInputManager:SendMouseButtonEvent(vp.X / 2, vp.Y / 2, 0, true, game, 0)
					task.wait(0.03)
					VirtualInputManager:SendMouseButtonEvent(vp.X / 2, vp.Y / 2, 0, false, game, 0)
				end)
			end
			if b then
				task.wait(0.04)
				pcall(function() firesignal(b.MouseButton1Up) end)
			end
			if tool then
				task.wait(0.04)
				pcall(function() tool:Deactivate() end)
			end
			return
		end

		-- PC
		if mouse1click then
			pcall(mouse1click)
		elseif tool then
			pcall(function() tool:Activate() end)
			task.wait(0.04)
			pcall(function() tool:Deactivate() end)
		elseif VirtualInputManager then
			pcall(function()
				local vp = workspace.CurrentCamera.ViewportSize
				VirtualInputManager:SendMouseButtonEvent(vp.X / 2, vp.Y / 2, 0, true, game, 0)
				task.wait(0.03)
				VirtualInputManager:SendMouseButtonEvent(vp.X / 2, vp.Y / 2, 0, false, game, 0)
			end)
		end
	end

	local alvoPlr, adquiridoEm, erroAte, erroOff, ultTiro = nil, 0, 0, Vector3.zero, 0

	local function aimbot(cam, vp, dt)
		local centro = Vector2.new(vp.X / 2, vp.Y / 2)
		circulo.Visible = (S.aim or S.trigger) and S.mostrarFov
		circulo.Size = UDim2.fromOffset(S.fov * 2, S.fov * 2)
		circulo.Position = UDim2.fromScale(0.5, 0.5)
		if not S.aim then
			alvoPlr = nil
			M.alvo = nil
			return
		end

		local mirando = true
		local plr, parte = nil, nil

		-- travar no alvo: continua no mesmo jogador enquanto ele valer
		if S.travar and alvoPlr and alvoPlr.Parent then
			local char = vivo(alvoPlr)
			if char then
				local p = parteDe(char, cam, centro)
				if p then
					local v = cam:WorldToViewportPoint(p.Position)
					if v.Z > 0 and (Vector2.new(v.X, v.Y) - centro).Magnitude <= S.fov * 1.4
						and (not S.paredes or visivel(cam, p, char)) then
						plr, parte = alvoPlr, p
					end
				end
			end
		end
		if not plr then plr, parte = escolherAlvo(cam, centro) end

		if plr ~= alvoPlr then
			alvoPlr = plr
			adquiridoEm = tick()
			if plr and S.humanizar and math.random() * 100 < S.erro then
				erroAte = tick() + 0.6
				erroOff = Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1) * 3
			end
		end
		M.alvo = plr

		if mirando and plr and parte then
			if S.humanizar and tick() - adquiridoEm < S.atraso / 1000 then return end
			local pos = parte.Position
			if S.predicao > 0 then
				pos = pos + parte.AssemblyLinearVelocity * (S.predicao / 1000)
			end
			if S.humanizar then
				pos = pos + Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1) * (S.tremor / 10)
				if tick() < erroAte then pos = pos + erroOff end
			end
			-- suavização que não depende do FPS (100% = trava exata na cabeça a cada frame)
			local f = math.clamp(S.forca / 100, 0.02, 1)
			local alpha = 1 - (1 - f) ^ math.clamp((dt or 1 / 60) * 60, 0.25, 4)
			if S.metodo == 2 and mousemoverel then
				local v = cam:WorldToViewportPoint(pos)
				mousemoverel((v.X - centro.X) * alpha, (v.Y - centro.Y) * alpha)
			else
				local atual = cam.CFrame
				local desejo = CFrame.lookAt(atual.Position, pos)
				if S.humanizar then
					local ang = math.deg(math.acos(math.clamp(atual.LookVector:Dot(desejo.LookVector), -1, 1)))
					if ang > 0.001 then alpha = math.min(alpha, S.maxGiro / ang) end
				end
				cam.CFrame = atual:Lerp(desejo, alpha)
			end
		end
	end

	local avisouSemArma, ultChecagem = false, 0
	local function triggerbot(cam, vp)
		if not S.trigger then return end
		local agora = tick()
		if agora - ultTiro < S.triggerDelay / 1000 then return end
		if agora - ultChecagem < 0.03 then return end
		ultChecagem = agora
		local meu = meuJogador.Character
		-- só atira se tiver uma arma (Tool) na mão
		local temArma = meu and meu:FindFirstChildOfClass("Tool")
		if S.soComArma and not temArma then
			if not avisouSemArma then
				avisouSemArma = true
				status("Auto atirar", "Sem arma na mão: equipe uma arma")
			end
			return
		end
		avisouSemArma = false
		-- atira quando alguém visível entra dentro do círculo do FOV
		local plr, parte = escolherAlvo(cam, Vector2.new(vp.X / 2, vp.Y / 2))
		if not (plr and parte) then return end
		local char = plr.Character
		if not char or not visivel(cam, parte, char) then return end
		if S.aim then
			local v = cam:WorldToViewportPoint(parte.Position)
			local erro = (Vector2.new(v.X, v.Y) - Vector2.new(vp.X / 2, vp.Y / 2)).Magnitude
			if erro > 20 then return end -- espera a mira assentar na cabeça
		end
		ultTiro = tick()
		task.spawn(clicar)
	end

	----------------------------------------------------------
	-- ESP (leve: só desenha quem está no alcance)
	----------------------------------------------------------
	local objetos = {}

	local function novaLinha(pai)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BorderSizePixel = 0
		f.Visible = false
		f.Parent = pai
		return f
	end
	local function ligar(f, a, b, espessura)
		local d = b - a
		f.Size = UDim2.fromOffset(d.Magnitude, espessura)
		f.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
		f.Rotation = math.deg(math.atan2(d.Y, d.X))
		f.Visible = true
	end

	local function criarObj(plr)
		if plr == meuJogador or objetos[plr] then return end
		local pasta = Instance.new("Folder")
		pasta.Name = nomeAleatorio()
		pasta.Parent = overlay
		local o = { pasta = pasta }
		o.tracer = novaLinha(pasta)

		local caixa = Instance.new("Frame")
		caixa.BackgroundTransparency = 1
		caixa.BorderSizePixel = 0
		caixa.Visible = false
		caixa.Parent = pasta
		o.caixaBorda = borda(caixa, ACENTO, 0, 1.5)
		o.caixa = caixa

		o.vidaBg = novaLinha(pasta)
		o.vidaBg.BackgroundColor3 = Color3.new(0, 0, 0)
		o.vidaBg.BackgroundTransparency = 0.4
		o.vidaBg.AnchorPoint = Vector2.new(0, 0)
		o.vidaFill = novaLinha(pasta)
		o.vidaFill.AnchorPoint = Vector2.new(0, 0)

		local function rot(w, h)
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromOffset(w, h)
			t.TextSize = 11
			t.Font = Enum.Font.GothamBold
			t.TextStrokeTransparency = 0.3
			t.Visible = false
			t.Parent = pasta
			return t
		end
		o.vidaTxt = rot(26, 12)
		o.vidaTxt.TextXAlignment = Enum.TextXAlignment.Right
		o.nomeTxt = rot(150, 12)
		objetos[plr] = o
	end
	local function removerObj(plr)
		local o = objetos[plr]
		if o then
			o.pasta:Destroy()
			if o.cham then o.cham:Destroy() end
			objetos[plr] = nil
		end
	end
	local function ocultar(o)
		o.tracer.Visible = false
		o.caixa.Visible = false
		o.vidaBg.Visible = false
		o.vidaFill.Visible = false
		o.vidaTxt.Visible = false
		o.nomeTxt.Visible = false
		if o.cham then o.cham.Enabled = false end
	end
	for _, plr in ipairs(Players:GetPlayers()) do criarObj(plr) end
	conectar(Players.PlayerAdded, criarObj)
	conectar(Players.PlayerRemoving, removerObj)

	local function corDe(plr)
		if M.alvo == plr then return AMARELO end
		return ACENTO
	end

	local function esconder(o)
		if o.mostrando then
			o.mostrando = false
			ocultar(o)
		end
	end

	local function desenhar(cam, vp, plr, o, meuR)
		if S.espIgnorarTime and mesmoTime(plr) then return esconder(o) end
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local head = char and char:FindFirstChild("Head")
		if not (hum and root and head) or hum.Health <= 0 then return esconder(o) end
		local dist = meuR and (root.Position - meuR.Position).Magnitude or 0
		local cor = corDe(plr)
		o.mostrando = true

		if S.espCham then
			if not o.cham then
				local h = Instance.new("Highlight")
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.FillTransparency = 0.6
				h.OutlineColor = Color3.new(1, 1, 1)
				h.Parent = overlay
				o.cham = h
			end
			o.cham.Adornee = char
			o.cham.FillColor = cor
			o.cham.Enabled = true
		elseif o.cham then
			o.cham.Enabled = false
		end

		-- topo = cima da cabeça, base = sola do pé (medidas reais do personagem)
		local peAltura = (hum.RigType == Enum.HumanoidRigType.R6) and 3 or (hum.HipHeight + root.Size.Y / 2)
		local topo = cam:WorldToViewportPoint(head.Position + Vector3.new(0, head.Size.Y / 2, 0))
		local base = cam:WorldToViewportPoint(root.Position - Vector3.new(0, peAltura, 0))
		local ok = topo.Z > 0 and base.Z > 0 and (base.Y - topo.Y) > 2
		local alt = base.Y - topo.Y
		local larg = alt * 0.5
		local cx = (topo.X + base.X) / 2

		local caixaOn = ok and S.espCaixa
		o.caixa.Visible = caixaOn
		if caixaOn then
			o.caixaBorda.Color = cor
			o.caixa.Position = UDim2.fromOffset(cx - larg / 2, topo.Y)
			o.caixa.Size = UDim2.fromOffset(larg, alt)
		end

		local vidaOn = ok and S.espVida
		o.vidaBg.Visible = vidaOn
		o.vidaFill.Visible = vidaOn
		o.vidaTxt.Visible = vidaOn
		if vidaOn then
			local pct = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
			local bx = cx - larg / 2 - 6
			o.vidaBg.Position = UDim2.fromOffset(bx, topo.Y)
			o.vidaBg.Size = UDim2.fromOffset(3, alt)
			o.vidaFill.BackgroundColor3 = cor
			o.vidaFill.Position = UDim2.fromOffset(bx, topo.Y + alt * (1 - pct))
			o.vidaFill.Size = UDim2.fromOffset(3, alt * pct)
			o.vidaTxt.TextColor3 = cor
			o.vidaTxt.Text = tostring(math.floor(hum.Health))
			o.vidaTxt.Position = UDim2.fromOffset(bx - 28, topo.Y)
		end

		local nomeOn = ok and S.espNome
		o.nomeTxt.Visible = nomeOn
		if nomeOn then
			o.nomeTxt.TextColor3 = Color3.new(1, 1, 1)
			o.nomeTxt.Text = plr.DisplayName .. " [" .. math.floor(dist) .. "m]"
			o.nomeTxt.Position = UDim2.fromOffset(cx - 75, topo.Y - 15)
		end

		local linhaOn = ok and S.espLinha
		if linhaOn then
			o.tracer.BackgroundColor3 = cor
			ligar(o.tracer, Vector2.new(vp.X / 2, vp.Y), Vector2.new(cx, base.Y), 1)
		else
			o.tracer.Visible = false
		end
	end

	local contador, desenhando = 0, false
	local function esp(cam, vp)
		if S.espCham or S.espCaixa or S.espVida or S.espNome or S.espLinha then
			contador = contador + 1
			if M.fps < 15 and contador % 2 == 0 then return end -- só poupa se o FPS cair muito
			desenhando = true
			local meuR = meuRoot()
			for plr, o in pairs(objetos) do desenhar(cam, vp, plr, o, meuR) end
		elseif desenhando then
			desenhando = false
			for _, o in pairs(objetos) do ocultar(o) end
		end
	end

	RunService:BindToRenderStep("7VEN_AIM_LOOP", Enum.RenderPriority.Camera.Value + 1, function(dt)
		M.fps = M.fps * 0.9 + (1 / math.max(dt, 1 / 240)) * 0.1
		local cam = workspace.CurrentCamera
		if not cam then return end
		local vp = cam.ViewportSize
		aimbot(cam, vp, dt)
		triggerbot(cam, vp)
	end)

	RunService:BindToRenderStep("7VEN_ESP_LOOP", Enum.RenderPriority.Last.Value, function()
		local cam = workspace.CurrentCamera
		if cam then esp(cam, cam.ViewportSize) end
	end)

	----------------------------------------------------------
	-- PÁGINAS
	----------------------------------------------------------
	local pAim = novaPagina("Aimbot", "✚", "Mira assistida para jogos de tiro")
	criarToggle(pAim, "Ativar Aimbot", function(v) S.aim = v end)
	criarSeletor(pAim, "Mirar em", { "Cabeça", "Tronco" }, 1, function(i) S.parte = i end)
	criarSlider(pAim, "Tamanho do FOV", FOV_MIN, FOV_MAX, S.fov, "", function(v) S.fov = v end)
	criarToggle(pAim, "Mostrar círculo do FOV", function(v) S.mostrarFov = v end, true)
	criarSlider(pAim, "Força da trava (100 = gruda)", 1, 100, S.forca, "%", function(v) S.forca = v end)
	criarToggle(pAim, "Só mirar em quem está visível", function(v) S.paredes = v end, true)
	criarToggle(pAim, "Ignorar meu time", function(v) S.ignorarTime = v end)
	criarCabecalho(pAim, "AUTO ATIRAR")
	criarToggle(pAim, "Atirar quando alguém entra no FOV", function(v) S.trigger = v end)
	criarToggle(pAim, "Só com arma na mão", function(v) S.soComArma = v end, true)
	criarSlider(pAim, "Atraso do tiro", 0, 300, S.triggerDelay, "ms", function(v) S.triggerDelay = v end)

	local pEsp = novaPagina("ESP", "◉", "Veja os jogadores pelas paredes")
	criarToggle(pEsp, "Caixa", function(v) S.espCaixa = v end)
	criarToggle(pEsp, "Nome + distância", function(v) S.espNome = v end)
	criarToggle(pEsp, "Barra de vida", function(v) S.espVida = v end)
	criarToggle(pEsp, "Linha até o jogador", function(v) S.espLinha = v end)
	criarToggle(pEsp, "Contorno (chams)", function(v) S.espCham = v end)
	criarToggle(pEsp, "Esconder meu time", function(v) S.espIgnorarTime = v end)

	local pByp = novaPagina("Bypass", "◆", "Mira mais natural e discrição")
	criarToggle(pByp, "Mira humana", function(v)
		S.humanizar = v
		status("Bypass", v and "Mira com tremor, atraso e giro limitado" or "Mira direta")
	end)
	criarSlider(pByp, "Intensidade", 1, 10, S.intensidade, "", function(v)
		S.intensidade = v
		S.tremor = v * 0.6
		S.atraso = v * 24
		S.erro = v * 1.6
		S.maxGiro = math.max(12 - v * 1.2, 1)
	end)
	criarBotao(pByp, "Esconder painel", "toque na logo p/ voltar", function() janela.Visible = false end)
	criarBotao(pByp, "Botão de pânico", "apaga tudo", function() descarregar() end)
	criarInfo(pByp, "Toque na logo pra esconder ou mostrar o painel. No PC: End apaga tudo e RightShift esconde. Cada jogo tem seu anti-cheat e nada aqui garante que você não seja banido.", 64)

	local pCol = novaPagina("Coletar", "✦", "Pega e equipa armas soltas, de qualquer distância")
	do
		local PAL_ARMA = { "pistola", "glock", "fuzil", "rifle", "shotgun", "escopeta", "espingarda", "metralhadora",
			"revolver", "revólver", "uzi", "taser", "faca", "machete", "carabina", "sniper", "magnum", "colt",
			"beretta", "taurus", "calibre", "gun", "ak", "m4", "mp5", "fal", "smg", "awp", "g18", "tec9", "ar15" }
		local PAL_PEGAR = { "pegar", "coletar", "pick", "loot", "pegue", "equipar" }

		local function ehArma(txt)
			local low = string.lower(txt or "")
			if low == "" then return false end
			if string.find(low, "%f[%a]armas?%f[%A]") then return true end
			for _, p in ipairs(PAL_ARMA) do
				if #p <= 4 then
					if string.find(low, "%f[%a]" .. p .. "%f[%A]") then return true end
				elseif string.find(low, p, 1, true) then
					return true
				end
			end
			return false
		end
		local function falaPegar(txt)
			local low = string.lower(txt or "")
			for _, p in ipairs(PAL_PEGAR) do
				if string.find(low, p, 1, true) then return true end
			end
			return false
		end

		local itens, linhasCol = {}, {}
		local coletando, escaneando, auto, qualquerItem, irAteLa = false, false, false, false, false
		local recentes = {} -- [instância] = quando tentei coletar

		local function dentroDeJogador(d)
			if d:FindFirstAncestorOfClass("Backpack") then return true end
			local o = d.Parent
			while o and o ~= workspace do
				if o:FindFirstChildOfClass("Humanoid") then return true end
				o = o.Parent
			end
			return false
		end

		local function posDe(o)
			if o:IsA("BasePart") then return o.Position, o end
			if o:IsA("Attachment") then return o.WorldPosition, o.Parent end
			if o:IsA("Model") then
				local p = o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart", true)
				if p then return p.Position, p end
			end
			return nil
		end

		local function fazerEscaneamento()
			local achados, vistos, n = {}, {}, 0
			local function add(inst, nome, parte, prompt)
				if vistos[inst] or not parte then return end
				vistos[inst] = true
				table.insert(achados, { inst = inst, nome = nome, parte = parte, prompt = prompt })
			end
			for _, d in ipairs(workspace:GetDescendants()) do
				n += 1
				if n % 800 == 0 then
					task.wait()
					if not ativo then return achados end
				end
				if d:IsA("Tool") then
					if not dentroDeJogador(d) and (qualquerItem or ehArma(d.Name)) then
						local h = d:FindFirstChild("Handle") or d:FindFirstChildWhichIsA("BasePart", true)
						add(d, d.Name, h, d:FindFirstChildWhichIsA("ProximityPrompt", true))
					end
				elseif d:IsA("ProximityPrompt") then
					if not d:FindFirstAncestorOfClass("Tool") and not dentroDeJogador(d) and d.Enabled then
						local dono = d.Parent
						local modelo = dono and dono:FindFirstAncestorOfClass("Model")
						local nome = (dono and dono.Name) or ""
						local nomeModelo = modelo and modelo.Name or ""
						local armaNome = ehArma(d.ObjectText) and d.ObjectText
							or ehArma(nome) and nome
							or ehArma(nomeModelo) and nomeModelo
						if armaNome or (qualquerItem and falaPegar(d.ActionText)) then
							local parte = nil
							if dono then
								local _, p = posDe(dono)
								parte = p
							end
							if not parte and modelo then
								local _, p = posDe(modelo)
								parte = p
							end
							local rotulo = (d.ObjectText ~= "" and d.ObjectText) or armaNome or nomeModelo ~= "" and nomeModelo or nome
							add(dono or d, rotulo, parte, d)
						end
					end
				end
			end
			return achados
		end

		local coletar -- definido abaixo

		local function redesenhar()
			for _, f in ipairs(linhasCol) do pcall(function() f:Destroy() end) end
			linhasCol = {}
			local r = meuRoot()
			if r then
				table.sort(itens, function(a, b)
					return (a.parte.Position - r.Position).Magnitude < (b.parte.Position - r.Position).Magnitude
				end)
			end
			for i = 1, math.min(#itens, 30) do
				local it = itens[i]
				local dist = r and math.floor((it.parte.Position - r.Position).Magnitude) or 0
				local f = criarBotao(pCol, it.nome, dist .. "m · coletar", function() coletar(it) end)
				table.insert(linhasCol, f)
			end
			if #itens == 0 then
				status("Coletar", "Nenhuma arma solta encontrada")
			else
				status("Coletar", #itens .. " arma(s) solta(s) no mapa")
			end
		end

		local function procurar()
			if escaneando then return end
			escaneando = true
			status("Coletar", "Procurando armas no mapa...")
			task.spawn(function()
				local ok, achados = pcall(fazerEscaneamento)
				escaneando = false
				if ok and ativo then
					itens = achados
					redesenhar()
				end
			end)
		end

		coletar = function(it)
			if coletando then return end
			local char = meuJogador.Character
			if not char then status("Coletar", "Personagem não encontrado") return end
			if not (it.parte and it.parte.Parent) then status("Coletar", "Item sumiu (alguém pegou?)") return end
			coletando = true
			task.spawn(function()
				local hrp = char:FindFirstChild("HumanoidRootPart")
				local hum = char:FindFirstChildOfClass("Humanoid")
				local mochila = meuJogador:FindFirstChildOfClass("Backpack")

				-- ferramentas que eu já tinha, pra reconhecer a nova depois
				local antes = {}
				if mochila then for _, t in ipairs(mochila:GetChildren()) do antes[t] = true end end
				for _, t in ipairs(char:GetChildren()) do antes[t] = true end

				local function achouNova()
					if mochila then
						for _, t in ipairs(mochila:GetChildren()) do
							if t:IsA("Tool") and not antes[t] then return t end
						end
					end
					for _, t in ipairs(char:GetChildren()) do
						if t:IsA("Tool") and not antes[t] then return t end
					end
					return nil
				end

				-- tenta pegar de onde você está (sem andar até a arma)
				local function tentar()
					local pr = it.prompt
					if pr and pr.Parent and fireproximityprompt then
						pcall(function()
							pr.MaxActivationDistance = 1e6
							pr.RequiresLineOfSight = false
							pr.HoldDuration = 0
						end)
						pcall(fireproximityprompt, pr)
					end
					local cd = it.inst:FindFirstChildWhichIsA("ClickDetector", true)
					if cd and fireclickdetector then
						pcall(function() cd.MaxActivationDistance = 1e6 end)
						pcall(fireclickdetector, cd)
					end
					if firetouchinterest and hrp then
						pcall(firetouchinterest, hrp, it.parte, 0)
						task.wait(0.05)
						pcall(firetouchinterest, hrp, it.parte, 1)
					end
					task.wait(0.5)
				end

				local function pegou()
					return achouNova() ~= nil or it.inst.Parent == nil or it.inst:IsDescendantOf(meuJogador)
						or it.inst:IsDescendantOf(char)
				end

				tentar()
				if not pegou() and irAteLa and hrp and it.parte.Parent then
					local volta = hrp.CFrame
					pcall(function()
						hrp.CFrame = CFrame.new(it.parte.Position + Vector3.new(0, 3, 0))
						task.wait(0.2)
						tentar()
					end)
					pcall(function() hrp.CFrame = volta end)
				end

				-- equipa a arma pega
				local ok = pegou()
				if ok and hum then
					local tool = achouNova()
					if not tool and it.inst:IsA("Tool") and mochila and it.inst.Parent == mochila then
						tool = it.inst
					end
					if tool and tool.Parent == mochila then pcall(function() hum:EquipTool(tool) end) end
				end

				coletando = false
				recentes[it.inst] = tick()
				if ok then
					status("Coletar", "Pegou e equipou: " .. it.nome)
				else
					status("Coletar", "Não pegou de longe. Ative 'Se falhar, ir até a arma'")
				end
				procurar()
			end)
		end

		criarBotao(pCol, "Procurar armas", "atualizar lista", procurar)
		criarToggle(pCol, "Coletar automático", function(v)
			auto = v
			if v then status("Coletar", "Automático ligado (risco de ban)") procurar() end
		end)
		criarToggle(pCol, "Mostrar qualquer item solto", function(v) qualquerItem = v procurar() end)
		criarToggle(pCol, "Se falhar, ir até a arma", function(v) irAteLa = v end)
		criarInfo(pCol, "Pega e equipa a arma sem sair do lugar. Se o servidor exigir estar perto, ligue 'Se falhar, ir até a arma'. O jogo já te expulsou por automação antes: use por sua conta e risco.", 52)

		abasInfo["Coletar"].frame.MouseButton1Click:Connect(procurar)

		task.spawn(function()
			while ativo do
				task.wait(5)
				local aberta = paginas["Coletar"].Visible and janela.Visible
				if auto or aberta then
					if auto and not coletando and #itens > 0 then
						local r = meuRoot()
						for _, it in ipairs(itens) do
							local livre = not recentes[it.inst] or tick() - recentes[it.inst] > 25
							if livre and it.parte and it.parte.Parent then
								coletar(it)
								break
							end
						end
					elseif not coletando then
						procurar()
					end
				end
			end
		end)
	end

	----------------------------------------------------------
	-- ROUBA v2 (acha o minigame sozinho, aprende a zona e acerta)
	-- Medido no vídeo: ponteiro gira p/ a direita (170°/s -> 300°/s),
	-- zona 61° -> 42° de largura, 10 acertos, congela ~1s após cada aperto,
	-- máximo 3 erros. O número do centro cai e o anel pisca verde ao acertar.
	----------------------------------------------------------
	local pRou = novaPagina("Rouba", "$", "Acerta o minigame do roubo sozinho")
	do
		local rodando = false
		local R = {} -- estado do minigame que está na tela
		local ultBusca, ultMsg, pressoes = 0, nil, 0
		local GuiService = game:GetService("GuiService")
		local NG, PASSO, TOL = 72, 5, 7 -- grade de 5° (72 posições) e folga de 7°
		local LARG_ZONA = { [10] = 61, [9] = 56, [8] = 54, [7] = 51, [6] = 47, [5] = 44, [4] = 43, [3] = 42, [2] = 42, [1] = 42, [0] = 42 }

		-- memória do que já aprendeu (continua valendo se rodar o script de novo)
		local MEM = ambiente.SEVEN_ROUBA_MEM
		if type(MEM) ~= "table" or type(MEM.fontes) ~= "table" then
			MEM = { atraso = 35, fontes = {} }
			ambiente.SEVEN_ROUBA_MEM = MEM
		end

		local function dizer(m)
			if m ~= ultMsg then
				ultMsg = m
				status("Rouba", m)
			end
		end

		local function limpar()
			for k in pairs(R) do R[k] = nil end
		end

		----------------------------------------------------
		-- utilidades
		----------------------------------------------------
		local function wrap(a) return (a + 180) % 360 - 180 end

		local function angulo(o)
			local ok, r = pcall(function() return o.AbsoluteRotation end)
			if ok and type(r) == "number" then return r end
			local s, x = 0, o
			while x and x:IsA("GuiObject") do
				s = s + x.Rotation
				x = x.Parent
			end
			return s
		end

		local function aparecendo(o)
			local x = o
			while x and x ~= playerGui do
				if x:IsA("GuiObject") and not x.Visible then return false end
				if x:IsA("ScreenGui") and not x.Enabled then return false end
				x = x.Parent
			end
			return x == playerGui
		end

		local function ehVermelho(c) return c.R > 0.55 and c.G < 0.38 and c.B < 0.42 end
		local function ehVerde(c) return c.G > 0.6 and c.G > c.R * 1.35 and c.G > c.B * 1.1 end

		local function coresDe(o)
			local lista = {}
			if o.BackgroundTransparency < 0.9 then table.insert(lista, o.BackgroundColor3) end
			if (o:IsA("ImageLabel") or o:IsA("ImageButton")) and o.ImageTransparency < 0.9 then
				table.insert(lista, o.ImageColor3)
			end
			for _, c in ipairs(o:GetChildren()) do
				if c:IsA("UIStroke") and c.Enabled and c.Transparency < 0.9 then
					table.insert(lista, c.Color)
				elseif c:IsA("UIGradient") and c.Enabled then
					for _, k in ipairs(c.Color.Keypoints) do table.insert(lista, k.Value) end
				end
			end
			return lista
		end

		local function larguraDe(n)
			if not n then return 45 end
			return LARG_ZONA[math.max(0, math.min(10, n))] or 45
		end

		----------------------------------------------------
		-- achar o minigame na tela
		----------------------------------------------------
		local function procurarAncora()
			for _, sg in ipairs(playerGui:GetChildren()) do
				if sg ~= gui and sg ~= overlay and sg:IsA("ScreenGui") and sg.Enabled then
					for _, d in ipairs(sg:GetDescendants()) do
						if d:IsA("TextLabel") and d.Visible and d.TextTransparency < 0.95 and #d.Text < 80 then
							if string.find(string.upper(d.Text), "ERROS", 1, true) and aparecendo(d) then
								return d
							end
						end
					end
				end
			end
			return nil
		end

		local function acharRaiz(ancora)
			local x = ancora.Parent
			while x and x ~= playerGui do
				local tecla, num
				for _, d in ipairs(x:GetDescendants()) do
					if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Visible then
						local t = (d.Text:gsub("%s", ""))
						if not tecla and #t == 1 and t:match("%a") then
							tecla = d
						elseif not num and #t <= 3 and t:match("^%d+$") then
							num = d
						end
					end
				end
				if tecla and num then return x, tecla, num end
				x = x.Parent
			end
			return nil
		end

		-- ponteiro = menor objeto vermelho; zonas = até 4 objetos verdes
		local function analisar(raiz)
			local agulha, menor = nil, math.huge
			local zonas = {}
			for _, d in ipairs(raiz:GetDescendants()) do
				if d:IsA("GuiObject") and not d:IsA("TextLabel") and not d:IsA("TextButton") and d.Visible then
					local area = d.AbsoluteSize.X * d.AbsoluteSize.Y
					if area > 0 then
						local verm, verd = false, false
						for _, c in ipairs(coresDe(d)) do
							if ehVermelho(c) then verm = true end
							if ehVerde(c) then verd = true end
						end
						if verm and area < menor then agulha, menor = d, area end
						if verd and #zonas < 4 then table.insert(zonas, d) end
					end
				end
			end
			return agulha, zonas
		end

		-- centro do anel: maior objeto quadrado que tem o ponteiro na borda
		local function acharAnel(raiz, agulha)
			local melhor, ma = nil, 0
			local p = agulha.AbsolutePosition + agulha.AbsoluteSize / 2
			for _, d in ipairs(raiz:GetDescendants()) do
				if d:IsA("GuiObject") and d.Visible and d ~= agulha then
					local s = d.AbsoluteSize
					if s.X > 30 and math.abs(s.X - s.Y) < s.X * 0.12 then
						local c = d.AbsolutePosition + s / 2
						local dist = (c - p).Magnitude
						if dist > s.X * 0.3 and dist < s.X * 0.62 and s.X > ma then
							melhor, ma = d, s.X
						end
					end
				end
			end
			if melhor then
				local c = melhor.AbsolutePosition + melhor.AbsoluteSize / 2
				return c.X, c.Y, ma
			end
			return nil
		end

		local function lerErros()
			if R.ancora then
				local a, b = string.match(R.ancora.Text, "(%d+)%s*/%s*(%d+)")
				if a and b then return tonumber(a), tonumber(b) end
			end
			return nil, nil
		end

		local function lerNum()
			if R.num and R.num.Parent then
				return tonumber((R.num.Text:gsub("%s", "")))
			end
			return nil
		end

		----------------------------------------------------
		-- FONTES: jeitos possíveis de ler onde a zona verde está
		----------------------------------------------------
		local function ladoGrad(g)
			local soma, n = 0, 0
			for _, k in ipairs(g.Color.Keypoints) do
				if ehVerde(k.Value) then soma = soma + k.Time; n = n + 1 end
			end
			if n == 0 then
				for _, k in ipairs(g.Transparency.Keypoints) do
					if k.Value < 0.5 then soma = soma + k.Time; n = n + 1 end
				end
			end
			if n == 0 then return 90 end
			return (soma / n >= 0.5) and 90 or 270
		end

		local function montarFontes(zonas)
			local lista, cont = {}, {}
			local function add(tipo, obj, g, prior, c0)
				local k = tipo .. ":" .. obj.Name .. ":" .. obj.ClassName
				cont[k] = (cont[k] or 0) + 1
				k = k .. "#" .. cont[k]
				table.insert(lista, { key = k, tipo = tipo, obj = obj, g = g, prior = prior, c0 = c0 })
			end
			for _, z in ipairs(zonas) do
				for _, ch in ipairs(z:GetChildren()) do
					if ch:IsA("UIGradient") then
						add("grad", z, ch, 3, ladoGrad(ch))
					elseif ch:IsA("UIStroke") then
						for _, g in ipairs(ch:GetChildren()) do
							if g:IsA("UIGradient") then add("grad", z, g, 3, ladoGrad(g)) end
						end
					end
				end
				add("rot", z, nil, 2, 0)
				if R.cx and R.anelD and z.AbsoluteSize.X < R.anelD * 0.6 then
					add("geom", z, nil, 1, 0)
				end
			end
			return lista
		end

		local function valorFonte(s)
			if not (s.obj and s.obj.Parent) then return nil end
			if s.tipo == "rot" then
				return angulo(s.obj)
			elseif s.tipo == "grad" then
				if not s.g.Parent then return nil end
				return angulo(s.obj) + s.g.Rotation
			elseif s.tipo == "geom" and R.cx then
				local c = s.obj.AbsolutePosition + s.obj.AbsoluteSize / 2
				return math.deg(math.atan2(c.X - R.cx, -(c.Y - R.cy))) % 360
			end
			return nil
		end

		local function fontesValidas()
			if not R.fontes or #R.fontes == 0 then return false end
			for _, s in ipairs(R.fontes) do
				if not (s.obj and s.obj.Parent and aparecendo(s.obj)) then return false end
			end
			return true
		end

		-- ângulo do ponteiro (por Rotation, ou pela posição se ele não girar)
		local function anguloPonteiro()
			local aR = angulo(R.agulha)
			if R.cx then
				local c = R.agulha.AbsolutePosition + R.agulha.AbsoluteSize / 2
				local aP = math.deg(math.atan2(c.X - R.cx, -(c.Y - R.cy))) % 360
				if R.ultR then
					R.accR = R.accR + math.abs(wrap(aR - R.ultR))
					R.accP = R.accP + math.abs(wrap(aP - R.ultP))
				end
				R.ultR, R.ultP = aR, aP
				if not R.modo and R.accR + R.accP > 90 then
					R.modo = (R.accR >= R.accP * 0.5) and "rot" or "pos"
				end
				if R.modo == "pos" then return aP end
			end
			return aR
		end

		----------------------------------------------------
		-- APRENDIZADO: cada aperto (meu ou seu) ensina onde a zona fica
		----------------------------------------------------
		local function memDe(key)
			local f = MEM.fontes[key]
			if not f then
				f = { via = {}, ok = 0, morta = false }
				for i = 1, NG do f.via[i] = true end
				MEM.fontes[key] = f
			end
			return f
		end

		local function cDe(i) return (i - 1) * PASSO - 180 end
		local function iDe(c) return (math.floor((wrap(c) + 180) / PASSO + 0.5) % NG) + 1 end

		-- melhor deslocamento c: prefere números "redondos" (c0, +90, +180, +270),
		-- senão o meio da maior faixa que ainda não foi descartada
		local function melhorC(f, c0)
			local total = 0
			for i = 1, NG do if f.via[i] then total = total + 1 end end
			if total == 0 then return nil end
			for k = 0, 3 do
				local c = wrap(c0 + 90 * k)
				if f.via[iDe(c)] then return c, total, true end
			end
			local ini
			for i = 1, NG do
				if not f.via[i] then ini = i break end
			end
			if not ini then return c0, total, true end
			local melhor, atual = nil, nil
			for j = 0, NG - 1 do
				local idx = ((ini + j - 1) % NG) + 1
				if f.via[idx] then
					if not atual then atual = { ini = idx, len = 0 } end
					atual.len = atual.len + 1
					if not melhor or atual.len > melhor.len then melhor = atual end
				else
					atual = nil
				end
			end
			return wrap(cDe(melhor.ini) + (melhor.len - 1) * PASSO / 2), total, false
		end

		local function escolher()
			local melhor, mc, ms = nil, nil, -math.huge
			for _, s in ipairs(R.fontes or {}) do
				local f = memDe(s.key)
				if not f.morta then
					local c, len, redondo = melhorC(f, s.c0)
					if c then
						local score = f.ok * 10 + s.prior * 2 - len / NG * 3 + (redondo and 4 or 0)
						if score > ms then melhor, mc, ms = s, c, score end
					end
				end
			end
			return melhor, mc
		end

		local function aprender(ev, acertou)
			local algum = false
			for key, e in pairs(ev.vals) do
				local f = memDe(key)
				if not f.morta then
					local resta = 0
					for i = 1, NG do
						if f.via[i] then
							local d = math.abs(wrap(ev.p - (e + cDe(i))))
							local bom
							if acertou then bom = d <= ev.hw + TOL else bom = d > ev.hw - TOL end
							if bom then resta = resta + 1 else f.via[i] = false end
						end
					end
					if resta == 0 then
						f.morta = true
					else
						if acertou then f.ok = f.ok + 1 end
						algum = true
					end
				end
			end
			if not algum then MEM.fontes = {} end -- o que sabia não servia: recomeça do zero
		end

		----------------------------------------------------
		-- apertar a tecla
		----------------------------------------------------
		local function botaoDa(lbl, raiz)
			local x = lbl
			while x and x ~= raiz.Parent do
				if x:IsA("TextButton") or x:IsA("ImageButton") then return x end
				x = x.Parent
			end
			return nil
		end

		local function apertar(lbl, raiz)
			task.spawn(function()
				local letra = "T"
				if lbl and lbl.Parent then
					local t = (lbl.Text:gsub("%s", "")):upper()
					if #t == 1 and t:match("%a") then letra = t end
				end

				local celular = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
				local btn = celular and botaoDa(lbl, raiz) or nil
				if btn then
					local ok = false
					if firesignal then
						ok = pcall(function()
							firesignal(btn.MouseButton1Down)
							firesignal(btn.Activated)
							firesignal(btn.MouseButton1Click)
						end)
					end
					if not ok and VirtualInputManager then
						pcall(function()
							local p = btn.AbsolutePosition + btn.AbsoluteSize / 2
							local y = p.Y + GuiService:GetGuiInset().Y
							VirtualInputManager:SendMouseButtonEvent(p.X, y, 0, true, game, 0)
							task.wait(0.03)
							VirtualInputManager:SendMouseButtonEvent(p.X, y, 0, false, game, 0)
						end)
					end
					return
				end

				local ok = false
				if VirtualInputManager then
					ok = pcall(function()
						local code = Enum.KeyCode[letra]
						VirtualInputManager:SendKeyEvent(true, code, false, game)
						task.wait(0.04)
						VirtualInputManager:SendKeyEvent(false, code, false, game)
					end)
				end
				if not ok and keypress and keyrelease then
					pcall(function()
						keypress(string.byte(letra))
						task.wait(0.04)
						keyrelease(string.byte(letra))
					end)
				end
			end)
		end

		----------------------------------------------------
		-- diagnóstico (copia a estrutura do minigame)
		----------------------------------------------------
		local function cor3(c)
			return ("%.0f,%.0f,%.0f"):format(c.R * 255, c.G * 255, c.B * 255)
		end

		local function despejar(raiz)
			local linhas = {}
			local function rec(o, nivel)
				if #linhas >= 160 then return end
				local s = string.rep("  ", nivel) .. o.ClassName .. " '" .. o.Name .. "'"
				if o:IsA("GuiObject") then
					s = s .. (" vis=%s rot=%.0f abs=%.0f tam=%.0fx%.0f bg=%s/%.1f"):format(
						tostring(o.Visible), o.Rotation, angulo(o),
						o.AbsoluteSize.X, o.AbsoluteSize.Y,
						cor3(o.BackgroundColor3), o.BackgroundTransparency)
				end
				if o:IsA("ImageLabel") or o:IsA("ImageButton") then
					s = s .. " img=" .. cor3(o.ImageColor3) .. " id=" .. tostring(o.Image)
				end
				if o:IsA("TextLabel") or o:IsA("TextButton") then
					s = s .. " txt='" .. o.Text .. "'"
				end
				if o:IsA("UIStroke") then
					s = s .. " cor=" .. cor3(o.Color) .. (" esp=%.0f"):format(o.Thickness)
				end
				if o:IsA("UIGradient") then
					s = s .. (" rot=%.0f off=%.2f,%.2f"):format(o.Rotation, o.Offset.X, o.Offset.Y)
					for _, k in ipairs(o.Color.Keypoints) do
						s = s .. (" [%.2f=%s]"):format(k.Time, cor3(k.Value))
					end
					for _, k in ipairs(o.Transparency.Keypoints) do
						s = s .. (" (%.2f t=%.2f)"):format(k.Time, k.Value)
					end
				end
				table.insert(linhas, s)
				for _, c in ipairs(o:GetChildren()) do rec(c, nivel + 1) end
			end
			rec(raiz, 0)
			return table.concat(linhas, "\n")
		end

		local function copiarDiagnostico(raiz)
			local dump = despejar(raiz)
			print("[7VEN ROUBA] estrutura do minigame:\n" .. dump)
			return copiarTexto(dump)
		end

		----------------------------------------------------
		-- LOOP: cada quadro lê o ponteiro, aprende e aperta na hora certa
		----------------------------------------------------
		local function passo(dt)
			local agora = tick()

			-- 1) o minigame está na tela? (acha sozinho, sem fazer nada)
			if not (R.raiz and R.ancora and R.ancora.Parent and aparecendo(R.ancora)) then
				if R.raiz then
					limpar()
					dizer("Minigame terminou — esperando o próximo…")
				end
				if agora - ultBusca >= 0.4 then
					ultBusca = agora
					local anc = procurarAncora()
					if anc then
						local raiz, tecla, num = acharRaiz(anc)
						if raiz then
							R.raiz, R.ancora, R.tecla, R.num = raiz, anc, tecla, num
							R.inicio, R.jitter = agora, 0
							R.accR, R.accP, R.fluindo, R.parados = 0, 0, 0, 0
							dizer("Minigame detectado! Procurando o ponteiro…")
						end
					end
				end
				return
			end

			-- 2) ponteiro e zona(s)
			local agOk = R.agulha and R.agulha.Parent and aparecendo(R.agulha)
			if not (agOk and fontesValidas()) then
				if agora - (R.ultAn or 0) >= 0.2 then
					R.ultAn = agora
					local ag, zonas = analisar(R.raiz)
					if ag then
						if ag ~= R.agulha then
							R.agulha = ag
							R.modo, R.ultR, R.ultP, R.ultAng = nil, nil, nil, nil
							R.accR, R.accP = 0, 0
							R.cx, R.cy, R.anelD = acharAnel(R.raiz, ag)
						end
						R.fontes = montarFontes(zonas)
					end
				end
				if not (R.agulha and R.agulha.Parent and R.fontes and #R.fontes > 0) then
					if agora - R.inicio > 2 and not R.dump then
						R.dump = true
						local copiou = copiarDiagnostico(R.raiz)
						dizer(copiou and "Não achei ponteiro/zona — diagnóstico copiado, cole no chat"
							or "Não achei ponteiro/zona — veja o console (F9)")
					end
					return
				end
			end

			-- 3) ângulo e velocidade do ponteiro
			local ang = anguloPonteiro()
			local vraw = 0
			if R.ultAng and dt > 0 then vraw = wrap(ang - R.ultAng) / dt end
			R.ultAng = ang
			R.vel = R.vel and (R.vel * 0.5 + vraw * 0.5) or vraw
			local av = math.abs(vraw)

			if av > 60 and av < 600 then
				R.fluindo = (R.fluindo or 0) + 1
			else
				R.fluindo = 0
			end

			if av > 60 then
				-- girando: guarda uma "foto" do que cada fonte lê agora
				R.movendo, R.parados = true, 0
				if av < 600 then
					local snap = {}
					for _, s in ipairs(R.fontes) do
						local v = valorFonte(s)
						if v then snap[s.key] = v end
					end
					R.hist = R.hist or {}
					table.insert(R.hist, { t = agora, snap = snap, n = lerNum(), e = (lerErros()) })
					while #R.hist > 1 and R.hist[1].t < agora - 0.5 do table.remove(R.hist, 1) end
				end
				if R.apertou and R.vistoParado then R.apertou = false end
			elseif av < 12 then
				R.parados = (R.parados or 0) + 1
				-- ponteiro congelou = alguém apertou (eu ou você)
				if R.movendo and R.parados == 2 and R.hist and #R.hist > 0 then
					-- usa a foto de ~0,1s antes (antes do número/zona mudarem)
					local h = R.hist[1]
					for _, x in ipairs(R.hist) do
						if x.t <= agora - 0.1 then h = x end
					end
					R.ev = { p = ang, vals = h.snap, hw = larguraDe(h.n) / 2,
						t = agora, n0 = h.n, e0 = h.e }
					R.hist = nil
					R.movendo, R.vistoParado = false, true
					if R.apertou and R.decVel and math.abs(R.decVel) > 60 then
						-- quanto o ponteiro andou entre eu mandar e o jogo registrar
						local ms = wrap(ang - R.decAng) / R.decVel * 1000
						if ms >= 0 and ms <= 150 then
							MEM.atraso = math.max(10, math.min(120, MEM.atraso * 0.6 + ms * 0.4))
						end
					end
				end
			end

			-- 4) deu certo ou errou? (número do centro caiu = acerto, ERROS subiu = erro)
			if R.ev then
				local ev = R.ev
				local e = lerErros()
				local n = lerNum()
				local resultado
				if e and ev.e0 and e > ev.e0 then
					resultado = false
				elseif n and ev.n0 and n < ev.n0 then
					resultado = true
				end
				if resultado ~= nil then
					aprender(ev, resultado)
					R.ev, R.tRes = nil, agora
					if resultado then
						dizer(("✓ Acertou — faltam %s"):format(tostring(n)))
					else
						dizer(("✗ Errou (%d/3) — aprendendo com o erro"):format(e or 0))
					end
				elseif agora - ev.t > 1.2 then
					R.ev = nil
				end
			end

			-- 5) travas: esperando o ponteiro voltar a girar depois de apertar
			if R.apertou then
				if agora - R.tApertou > 2.5 then R.apertou = false end
				R.prev = nil
				return
			end
			if R.ev or (R.fluindo or 0) < 6 then
				R.prev = nil
				return
			end

			-- 6) qual leitura da zona usar? (a que o aprendizado mais confia)
			local s, c = escolher()
			if not s then
				MEM.fontes = {}
				R.prev = nil
				dizer("Reaprendendo a zona…")
				return
			end
			local e = valorFonte(s)
			if not e then R.prev = nil return end
			if R.chave ~= s.key then R.chave, R.prev = s.key, nil end
			local f = memDe(s.key)
			if agora - (R.tRes or 0) > 1.5 then
				dizer(("Mirando (%s) · acertos aprendidos: %d"):format(s.tipo, f.ok))
			end

			-- 7) o ponteiro vai passar pelo centro da zona agora?
			local alvo = e + c + R.jitter
			local diff = wrap(ang - alvo)
			local pred = wrap(diff + R.vel * MEM.atraso / 1000)
			local cruzou = R.prev ~= nil and ((R.prev < 0) ~= (pred < 0)) and math.abs(pred - R.prev) < 90
			R.prev = pred
			if cruzou or math.abs(pred) < 2 then
				R.apertou, R.tApertou, R.vistoParado = true, agora, false
				R.decAng, R.decVel = ang, R.vel
				R.jitter = math.random(-20, 20) / 10 -- varia o ponto de aperto (±2°)
				pressoes = pressoes + 1
				apertar(R.tecla, R.raiz)
			end
		end

		conectar(RunService.RenderStepped, function(dt)
			if not rodando or not ativo then return end
			local ok, err = pcall(passo, dt)
			if not ok then dizer("Erro interno: " .. tostring(err)) end
		end)

		----------------------------------------------------
		-- INTERFACE DA ABA
		----------------------------------------------------
		local pintarIniciar
		do
			local f = linha(pRou, 46)
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(1, -16, 1, -14)
			b.Position = UDim2.fromOffset(8, 7)
			b.BackgroundColor3 = ACENTO
			b.BorderSizePixel = 0
			b.AutoButtonColor = false
			b.Font = Enum.Font.GothamBold
			b.TextSize = 14
			b.TextColor3 = Color3.new(1, 1, 1)
			b.Text = "INICIAR"
			b.Parent = f
			arredondar(b, 8)
			pintarIniciar = function()
				b.Text = rodando and "ATIVO ✓   (toque p/ parar)" or "INICIAR"
				TweenService:Create(b, TweenInfo.new(0.15), {
					BackgroundColor3 = rodando and Color3.fromRGB(26, 150, 72) or ACENTO,
				}):Play()
			end
			b.MouseButton1Click:Connect(function()
				rodando = not rodando
				limpar()
				pintarIniciar()
				dizer(rodando and "Ativo — esperando o minigame aparecer…" or "Parado")
			end)
		end

		criarBotao(pRou, "Zerar aprendizado", "recomeçar", function()
			MEM.fontes = {}
			MEM.atraso = 35
			dizer("Aprendizado zerado")
		end)
		criarBotao(pRou, "Diagnóstico", "copiar estrutura", function()
			local raiz = R.raiz
			if not raiz then
				local anc = procurarAncora()
				if anc then raiz = acharRaiz(anc) end
			end
			if raiz then
				dizer(copiarDiagnostico(raiz) and "Diagnóstico copiado! Cole no chat" or "Diagnóstico no console (F9)")
			else
				dizer("Abra o minigame primeiro e toque de novo")
			end
		end)
		criarInfo(pRou, "Toque em INICIAR uma vez. Quando o minigame abrir, o hub acha o ponteiro e a zona sozinho e aperta na hora certa. Ele aprende a cada aperto (o seu também): se errar nas primeiras vezes, tente de novo que ele ajusta. Use por sua conta e risco (pode dar ban).", 86)
	end

	local pCred = novaPagina("Créditos", "★", "Quem fez o " .. NOME_HUB)
	criarInfo(pCred, "Criado por " .. DEV, 34)
	criarBotao(pCred, "Discord", "copiar link", function()
		status("Créditos", copiarTexto(DISCORD) and "Link do Discord copiado!" or "discord.gg/hC9sUpvfB")
	end)
	criarInfo(pCred, "Versão 1.1 · foco em jogos de tiro PvP", 34)

	mostrarAba("Aimbot")

	----------------------------------------------------------
	-- BOTÃO FLUTUANTE COM A LOGO (abre/fecha, arrasta)
	----------------------------------------------------------
	local botao = Instance.new("Frame")
	botao.Size = UDim2.fromOffset(56, 56)
	botao.Position = UDim2.new(0, 40, 0.5, -28)
	botao.BackgroundColor3 = Color3.new(0, 0, 0)
	botao.BorderSizePixel = 0
	botao.Parent = gui
	arredondar(botao, 28)
	borda(botao, ACENTO, 0.1, 2)
	local desenho = texto(botao, "✺", 34, ACENTO, true, true)
	local imagem = Instance.new("ImageLabel")
	imagem.Size = UDim2.new(1, 0, 1, 0)
	imagem.BackgroundTransparency = 1
	imagem.ScaleType = Enum.ScaleType.Crop
	imagem.Visible = false
	imagem.Parent = botao
	arredondar(imagem, 28)
	arrastar(botao, botao, function() janela.Visible = not janela.Visible end)

	carregarLogo(function(id)
		if not botao.Parent then return end
		imagem.Image = id
		imagem.Visible = true
		desenho.Visible = false
		logoMini.Image = id
		logoMini.Visible = true
		tituloTxt.Position = UDim2.fromOffset(44, 0)
		tituloTxt.Size = UDim2.new(1, -140, 1, 0)
	end)

	table.insert(aoDescarregar, function()
		S.aim, S.trigger = false, false
	end)
end

------------------------------------------------------------
-- TELA DE SENHA
------------------------------------------------------------
local function telaSenha(aoOk)
	local fundo = Instance.new("Frame")
	fundo.Size = UDim2.fromScale(1, 1)
	fundo.BackgroundColor3 = Color3.new(0, 0, 0)
	fundo.BackgroundTransparency = 0.35
	fundo.BorderSizePixel = 0
	fundo.Active = true
	fundo.Parent = gui

	local caixa = Instance.new("Frame")
	caixa.AnchorPoint = Vector2.new(0.5, 0.5)
	caixa.Position = UDim2.fromScale(0.5, 0.5)
	caixa.Size = UDim2.fromOffset(300, 230)
	caixa.BackgroundColor3 = Color3.new(1, 1, 1)
	caixa.BackgroundTransparency = 0.05
	caixa.BorderSizePixel = 0
	caixa.Parent = fundo
	arredondar(caixa, 14)
	borda(caixa, ACENTO, 0.25, 1.5)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, FUNDO),
		ColorSequenceKeypoint.new(0.5, FUNDO),
		ColorSequenceKeypoint.new(1, ACENTO_ESC),
	})
	g.Parent = caixa
	local escala = Instance.new("UIScale")
	escala.Parent = caixa
	local function ajustar()
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(800, 400)
		escala.Scale = math.clamp((vp.Y - 20) / 230, 0.5, 1)
	end
	ajustar()

	local logo = Instance.new("Frame")
	logo.AnchorPoint = Vector2.new(0.5, 0)
	logo.Position = UDim2.new(0.5, 0, 0, 14)
	logo.Size = UDim2.fromOffset(64, 64)
	logo.BackgroundColor3 = Color3.new(0, 0, 0)
	logo.BorderSizePixel = 0
	logo.Parent = caixa
	arredondar(logo, 32)
	borda(logo, ACENTO, 0.1, 2)
	local simbolo = texto(logo, "✺", 38, ACENTO, true, true)
	local img = Instance.new("ImageLabel")
	img.Size = UDim2.new(1, 0, 1, 0)
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Crop
	img.Visible = false
	img.Parent = logo
	arredondar(img, 32)
	carregarLogo(function(id)
		if img.Parent then
			img.Image = id
			img.Visible = true
			simbolo.Visible = false
		end
	end)

	local titulo = texto(caixa, NOME_HUB, 18, TEXTO, true, true)
	titulo.Position = UDim2.fromOffset(0, 84)
	titulo.Size = UDim2.new(1, 0, 0, 24)
	local sub = texto(caixa, "Digite a senha para entrar", 12, MUTE, false, true)
	sub.Position = UDim2.fromOffset(0, 108)
	sub.Size = UDim2.new(1, 0, 0, 18)

	local campo = Instance.new("Frame")
	campo.AnchorPoint = Vector2.new(0.5, 0)
	campo.Position = UDim2.new(0.5, 0, 0, 134)
	campo.Size = UDim2.fromOffset(220, 34)
	campo.BackgroundColor3 = Color3.fromRGB(14, 10, 12)
	campo.BackgroundTransparency = 0.15
	campo.BorderSizePixel = 0
	campo.Parent = caixa
	arredondar(campo, 8)
	borda(campo, ACENTO, 0.4)

	local tb = Instance.new("TextBox")
	tb.Size = UDim2.new(1, 0, 1, 0)
	tb.BackgroundTransparency = 1
	tb.Text = ""
	tb.TextTransparency = 1 -- o texto fica invisível; os pontinhos aparecem no lugar
	tb.PlaceholderText = "senha"
	tb.PlaceholderColor3 = MUTE
	tb.TextSize = 16
	tb.Font = Enum.Font.GothamBold
	tb.ClearTextOnFocus = false
	tb.Parent = campo
	local pontos = texto(campo, "", 20, TEXTO, true, true)
	pontos.Active = false
	tb:GetPropertyChangedSignal("Text"):Connect(function()
		pontos.Text = string.rep("•", #tb.Text)
	end)

	local botaoEntrar = Instance.new("TextButton")
	botaoEntrar.AnchorPoint = Vector2.new(0.5, 0)
	botaoEntrar.Position = UDim2.new(0.5, 0, 0, 178)
	botaoEntrar.Size = UDim2.fromOffset(220, 36)
	botaoEntrar.BackgroundColor3 = ACENTO
	botaoEntrar.BorderSizePixel = 0
	botaoEntrar.Text = "Entrar"
	botaoEntrar.TextColor3 = Color3.new(1, 1, 1)
	botaoEntrar.Font = Enum.Font.GothamBold
	botaoEntrar.TextSize = 15
	botaoEntrar.Parent = caixa
	arredondar(botaoEntrar, 8)

	local tentativas, bloqueadoAte = 0, 0
	local function entrar()
		if tick() < bloqueadoAte then
			sub.Text = "Aguarde " .. math.ceil(bloqueadoAte - tick()) .. "s para tentar de novo"
			return
		end
		if tb.Text == SENHA then
			fundo:Destroy()
			aoOk()
			return
		end
		tentativas = tentativas + 1
		tb.Text = ""
		sub.TextColor3 = ACENTO
		if tentativas >= 5 then
			bloqueadoAte = tick() + 30
			tentativas = 0
			sub.Text = "Muitas tentativas. Aguarde 30s"
		else
			sub.Text = "Senha incorreta"
		end
		-- tremidinha na caixa
		local pos = caixa.Position
		task.spawn(function()
			for i = 1, 6 do
				caixa.Position = pos + UDim2.fromOffset(i % 2 == 0 and 8 or -8, 0)
				task.wait(0.04)
			end
			caixa.Position = pos
		end)
	end
	botaoEntrar.MouseButton1Click:Connect(entrar)
	tb.FocusLost:Connect(function(enter)
		if enter then entrar() end
	end)
end

telaSenha(iniciarHub)
