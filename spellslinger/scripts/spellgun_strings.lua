-- Переводы текстов мода. Английский — в spellgun_defs.lua (name / recipe_desc / describe / quotes)
-- и в EN_MSG ниже; здесь остальные языки. Если перевод есть, реплики персонажей берутся
-- только из него (персонажи без своей реплики говорят общую describe).
-- Стиль как у ванили: каламбур в названии и описании рецепта, у WX-78 — капслок без точки,
-- Вольфганг говорит о себе в третьем лице.

local L = {}

L.en =
{
    msg =
    {
        LOADED = "Locked and loaded.",
        OUT_OF_AMMO = "I'm all out. It wants %s.",
    },
}

---------------------------------------------------------------------------
L.ru =
{
    msg =
    {
        LOADED = "Заряжено. Взведено.",
        OUT_OF_AMMO = "Пусто. Ему нужно: %s.",
    },
    items =
    {
        spellgun_ammo_powder =
        {
            name = "Пороховое ядрышко",
            recipe_desc = "Маленькое, да удаленькое.",
            describe = "Мало ядра — много грома.",
            quotes =
            {
                WILLOW = "Маленькое И горючее. Мой типаж.",
                WICKERBOTTOM = "Селитра, уголь и камень. Примитивно, но действенно.",
                WX78 = "НИЗКОСОРТНОЕ ВЗРЫВНОЕ ЯДРО. СОЙДЁТ",
            },
        },
        spellgun_ammo_brass =
        {
            name = "Золотая пуля",
            recipe_desc = "Дорого, зато метко.",
            describe = "Каждая — на вес золота.",
            quotes =
            {
                WALTER = "Блестящие! Мама говорила такое в рот не брать.",
                WAXWELL = "Золото, потраченное на пули. Как это на меня похоже.",
                WOLFGANG = "Маленькие блестящие пульки. У Вольфганга для них есть маленькие блестящие пальцы!",
            },
        },
        spellgun_ammo_shadow =
        {
            name = "Тёмный заряд",
            recipe_desc = "Целиться необязательно. Шуметь — обязательно.",
            describe = "Их много. Темноты в них ещё больше.",
            quotes =
            {
                WAXWELL = "Топливо и ярость. Две мои любимые вещи.",
                WENDY = "Тьма, отлитая в пули. Как поэтично.",
                WILLOW = "Они шепчутся, когда их заряжаешь. Грубияны.",
            },
        },
        spellgun_ammo_lunar =
        {
            name = "Лунный патрон",
            recipe_desc = "Один выстрел. Точный. Навылет.",
            describe = "Светится, как луна. Бьёт сильнее.",
            quotes =
            {
                WICKERBOTTOM = "Гильза из лунного стекла. Восхитительно нестабильна.",
                WAXWELL = "Стрелять буду. Радоваться — увольте.",
                WORMWOOD = "Светлый камешек. Летит вжух.",
            },
        },
        spellgun_handcannon =
        {
            name = "Хрюкомёт",
            recipe_desc = "Громко, грубо, по-свински.",
            describe = "Бабахает на славу. Недолго.",
            quotes =
            {
                WALTER = "Воби, закрой уши!",
                WOLFGANG = "Маленькая труба делает большой шум! Вольфганг одобряет.",
                WX78 = "ПРИМИТИВНО. ГРОМКО. ПРИЕМЛЕМО",
                WICKERBOTTOM = "Довольно грубое применение пиротехнического искусства.",
                WILLOW = "Зажигалка с амбициями.",
            },
        },
        spellgun_revolver =
        {
            name = "Шестерняк",
            recipe_desc = "Шесть выстрелов, дюжина шестерёнок. Просто революция.",
            describe = "Всё крутится, всё вертится.",
            quotes =
            {
                WALTER = "Вот ЭТО настоящий револьвер первопроходца!",
                WX78 = "ОРУЖИЕ С ШЕСТЕРНЯМИ. НАКОНЕЦ ЧТО-ТО СО ВКУСОМ",
                WICKERBOTTOM = "Шестерни, схемы и доска. Инженерная смекалка при скромном бюджете.",
                WAXWELL = "Часовой механизм в деревянной рукояти. Кто-то читал мои записи.",
            },
        },
        spellgun_repeater =
        {
            name = "Теневая трещотка",
            recipe_desc = "Трещит без умолку. Пулями.",
            describe = "Никогда не замолкает.",
            quotes =
            {
                WAXWELL = "Тени никогда не умели слушать.",
                WENDY = "Сначала шепчет. Потом кричит.",
                WILLOW = "Ух, гудит, когда злится.",
                WX78 = "СКОРОСТРЕЛЬНОСТЬ: ОТЛИЧНО. РАСХОД РАССУДКА: НЕСУЩЕСТВЕННО",
            },
        },
        spellgun_lunarrifle =
        {
            name = "Лунострел",
            recipe_desc = "Целься в луну — попадёшь во всё по дороге.",
            describe = "Чем твёрже рука, тем больнее.",
            quotes =
            {
                WALTER = "Целься в луну, Воби! Даже если промажем, попадём... во всё остальное.",
                WICKERBOTTOM = "Лунное стекло даёт на редкость ровный ствол.",
                WAXWELL = "Фу. Он светит прямо на меня.",
                WORMWOOD = "Длинная светлая палка. Бьёт далеко. Бьёт насквозь.",
                WX78 = "ЛУННЫЙ ПРИБОР ТОЧНОСТИ. НЕ СМОТРЕТЬ В СТВОЛ",
            },
        },
    },
}

---------------------------------------------------------------------------
L.zh =
{
    msg =
    {
        LOADED = "子弹上膛，准备就绪。",
        OUT_OF_AMMO = "打光了。它要%s。",
    },
    items =
    {
        spellgun_ammo_powder =
        {
            name = "火药粉扑",
            recipe_desc = "不是往鼻子上扑的那种。",
            describe = "软乎乎？不。会爆炸？非常会。",
            quotes =
            {
                WILLOW = "又可爱又易燃。正是我的菜。",
                WICKERBOTTOM = "硝石、木炭加石头。可算不上化妆品。",
                WX78 = "低级爆炸颗粒。凑合能用",
            },
        },
        spellgun_ammo_brass =
        {
            name = "言归正弹",
            recipe_desc = "该干正事了。",
            describe = "咱们言归正传。",
            quotes =
            {
                WALTER = "亮晶晶的！妈妈说过这种东西不能放嘴里。",
                WAXWELL = "把金子浪费在子弹上。真像我的作风。",
                WOLFGANG = "亮晶晶的小子弹。沃尔夫冈有亮晶晶的小手指来拿！",
            },
        },
        spellgun_ammo_shadow =
        {
            name = "暗影弹",
            recipe_desc = "瞄不瞄准无所谓，响就够了。",
            describe = "值得一试。准确地说，值得试一打。",
            quotes =
            {
                WAXWELL = "燃料加怒火。我最爱的两样东西。",
                WENDY = "说到底，每一枪都是暗中摸索。",
                WILLOW = "装填的时候它们在窃窃私语。真没礼貌。",
            },
        },
        spellgun_ammo_lunar =
        {
            name = "疯月弹",
            recipe_desc = "一枪。打准。打穿。",
            describe = "彻底疯狂。彻底有效。",
            quotes =
            {
                WICKERBOTTOM = "月亮碎片做的弹壳。不稳定得令人愉悦。",
                WAXWELL = "我会开枪。但我拒绝享受。",
                WORMWOOD = "发光小石头。嗖地飞走。",
            },
        },
        spellgun_handcannon =
        {
            name = "猪猪炮筒",
            recipe_desc = "又响亮，又粗暴，还很有猪味。",
            describe = "真是轰动一时。真的就一时。",
            quotes =
            {
                WALTER = "沃比，捂住耳朵！",
                WOLFGANG = "小管子发出大声音！沃尔夫冈喜欢。",
                WX78 = "原始。吵闹。可以接受",
                WICKERBOTTOM = "对烟火艺术相当粗糙的运用。",
                WILLOW = "一个有野心的打火机。",
            },
        },
        spellgun_revolver =
        {
            name = "六齿左轮",
            recipe_desc = "六发子弹，一打齿轮。转出一场革命。",
            describe = "它就是转个不停。",
            quotes =
            {
                WALTER = "这才是正宗的拓荒者佩枪！",
                WX78 = "带齿轮的武器。终于有点品味了",
                WICKERBOTTOM = "齿轮、电路和一块木板。精打细算的巧思。",
                WAXWELL = "木柄里装着发条。有人偷看了我的笔记。",
            },
        },
        spellgun_repeater =
        {
            name = "暗影话痨",
            recipe_desc = "它有一肚子话要说，而且说得飞快。",
            describe = "它从不闭嘴。我大概也是。",
            quotes =
            {
                WAXWELL = "那些暗影从来就不善于倾听。",
                WENDY = "先是低语，然后是尖叫。",
                WILLOW = "哇，它生气的时候会嗡嗡响。",
                WX78 = "射速：优秀。理智消耗：无关紧要",
            },
        },
        spellgun_lunarrifle =
        {
            name = "登月枪",
            recipe_desc = "瞄准月亮，沿途统统射穿。",
            describe = "希望渺茫的一枪。但百发百中。",
            quotes =
            {
                WALTER = "沃比，向月亮开火！就算打偏了，也能打中……别的所有东西。",
                WICKERBOTTOM = "月亮碎片能做出异常笔直的枪管。",
                WAXWELL = "呃。它在冲我发光。",
                WORMWOOD = "长长的亮棍子。打得远。打得穿。",
                WX78 = "月球精密仪器。禁止窥视枪管",
            },
        },
    },
}

---------------------------------------------------------------------------
L.fr =
{
    msg =
    {
        LOADED = "Chargé et paré.",
        OUT_OF_AMMO = "Plus rien. Il lui faut : %s.",
    },
    items =
    {
        spellgun_ammo_powder =
        {
            name = "Houppette à poudre",
            recipe_desc = "Pas celle qu'on se passe sur le nez.",
            describe = "Duveteuse ? Non. Explosive ? Très.",
            quotes =
            {
                WILLOW = "Mignonne ET inflammable. Mon genre.",
                WICKERBOTTOM = "Salpêtre, charbon et pierre. Rien d'un cosmétique.",
                WX78 = "BOULETTE À BOUM BAS DE GAMME. ÇA IRA",
            },
        },
        spellgun_ammo_brass =
        {
            name = "Clous de laiton",
            recipe_desc = "Passons aux choses sérieuses.",
            describe = "Entrons dans le vif du sujet.",
            quotes =
            {
                WALTER = "Ça brille ! Maman a dit de ne jamais en mettre dans ma bouche.",
                WAXWELL = "De l'or gaspillé en balles. Tout à fait mon style.",
                WOLFGANG = "Petites balles brillantes. Wolfgang a petits doigts brillants pour elles !",
            },
        },
        spellgun_ammo_shadow =
        {
            name = "Balles d'ombre",
            recipe_desc = "Viser est facultatif. Le bruit, non.",
            describe = "Ça vaut le coup. Une douzaine de coups, même.",
            quotes =
            {
                WAXWELL = "Combustible et fureur. Deux de mes choses préférées.",
                WENDY = "Au fond, chaque tir est un tir à l'aveugle.",
                WILLOW = "Elles chuchotent quand on les charge. Malpolies.",
            },
        },
        spellgun_ammo_lunar =
        {
            name = "Balle lunatique",
            recipe_desc = "Un seul tir. Qu'il compte. Qu'il traverse.",
            describe = "Complètement lunatique. Complètement efficace.",
            quotes =
            {
                WICKERBOTTOM = "Une douille en verre lunaire. Délicieusement instable.",
                WAXWELL = "Je tirerai. Je refuse d'y prendre plaisir.",
                WORMWOOD = "Petit caillou qui brille. Fait zoum.",
            },
        },
        spellgun_handcannon =
        {
            name = "Canon à lard",
            recipe_desc = "Gros calibre, parfum de lard. Fais tout sauter.",
            describe = "Un succès détonant. Bref.",
            quotes =
            {
                WALTER = "Woby, bouche-toi les oreilles !",
                WOLFGANG = "Petit tube fait gros bruit ! Wolfgang approuve.",
                WX78 = "PRIMITIF. BRUYANT. ACCEPTABLE",
                WICKERBOTTOM = "Une application plutôt grossière de l'art pyrotechnique.",
                WILLOW = "Un briquet qui a de l'ambition.",
            },
        },
        spellgun_revolver =
        {
            name = "Six-Rouages",
            recipe_desc = "Six coups, douze engrenages. Vraiment révolutionnaire.",
            describe = "Ça tourne, ça tourne...",
            quotes =
            {
                WALTER = "Ça, c'est une vraie arme de pionnier !",
                WX78 = "UNE ARME À ENGRENAGES. ENFIN QUELQUE CHOSE QUI A DU GOÛT",
                WICKERBOTTOM = "Engrenages, circuits et une planche. L'ingéniosité à petit prix.",
                WAXWELL = "Un mécanisme d'horlogerie dans une crosse en bois. Quelqu'un a lu mes notes.",
            },
        },
        spellgun_repeater =
        {
            name = "Moulin à paroles ombral",
            recipe_desc = "Il a beaucoup à dire, et il le dit très vite.",
            describe = "Il ne se tait jamais. Moi non plus, je suppose.",
            quotes =
            {
                WAXWELL = "Ces ombres n'ont jamais su écouter.",
                WENDY = "D'abord il chuchote. Ensuite il hurle.",
                WILLOW = "Oh, il bourdonne quand il est en colère.",
                WX78 = "CADENCE DE TIR : EXCELLENTE. PERTE DE SANTÉ MENTALE : SANS IMPORTANCE",
            },
        },
        spellgun_lunarrifle =
        {
            name = "Tir dans la lune",
            recipe_desc = "Vise la lune. Touche tout ce qu'il y a entre.",
            describe = "Un pari fou. Mais un tir sûr.",
            quotes =
            {
                WALTER = "Vise la lune, Woby ! Même si on la rate, on touchera... tout le reste.",
                WICKERBOTTOM = "Le verre lunaire fait un canon remarquablement droit.",
                WAXWELL = "Beurk. Il me fait de l'œil en brillant.",
                WORMWOOD = "Long bâton qui brille. Va loin. Va à travers.",
                WX78 = "INSTRUMENT LUNAIRE DE PRÉCISION. NE PAS REGARDER DANS LE CANON",
            },
        },
    },
}

---------------------------------------------------------------------------
-- Португальский (бразильский — официальный португальский в DST).
L.pt =
{
    msg =
    {
        LOADED = "Carregada e pronta.",
        OUT_OF_AMMO = "Acabou. Precisa de %s.",
    },
    items =
    {
        spellgun_ammo_powder =
        {
            name = "Almofadinha de pólvora",
            recipe_desc = "Não é daquelas de passar no nariz.",
            describe = "Fofinha? Não. Explosiva? Muito.",
            quotes =
            {
                WILLOW = "Fofa E inflamável. Bem o meu tipo.",
                WICKERBOTTOM = "Salitre, carvão e pedra. Nada de cosmético.",
                WX78 = "BOLINHA EXPLOSIVA DE SEGUNDA. SERVE",
            },
        },
        spellgun_ammo_brass =
        {
            name = "Balas de latão",
            recipe_desc = "Hora de ir direto ao ponto.",
            describe = "Vamos direto ao assunto.",
            quotes =
            {
                WALTER = "Brilhantes! Minha mãe disse para nunca colocar isso na boca.",
                WAXWELL = "Ouro desperdiçado em balas. Bem o meu estilo.",
                WOLFGANG = "Balinhas brilhantes. Wolfgang tem dedinhos brilhantes para elas!",
            },
        },
        spellgun_ammo_shadow =
        {
            name = "Balas sombrias",
            recipe_desc = "Mirar é opcional. O barulho, não.",
            describe = "Vale a tentativa. Uma dúzia delas, aliás.",
            quotes =
            {
                WAXWELL = "Combustível e fúria. Duas das minhas coisas preferidas.",
                WENDY = "No fundo, cada tiro é um tiro no escuro.",
                WILLOW = "Elas sussurram quando a gente carrega. Mal-educadas.",
            },
        },
        spellgun_ammo_lunar =
        {
            name = "Bala lunática",
            recipe_desc = "Um tiro. Que conte. Que atravesse.",
            describe = "Completamente louca. Completamente eficaz.",
            quotes =
            {
                WICKERBOTTOM = "Um invólucro de vidro lunar. Deliciosamente instável.",
                WAXWELL = "Vou atirar. Me recuso a gostar.",
                WORMWOOD = "Pedrinha brilhante. Faz zum.",
            },
        },
        spellgun_handcannon =
        {
            name = "Canhão de toucinho",
            recipe_desc = "Barulhento, bruto e bem porco. Vai pelos ares.",
            describe = "Um verdadeiro estouro. Curto.",
            quotes =
            {
                WALTER = "Woby, tampa os ouvidos!",
                WOLFGANG = "Tubo pequeno faz barulho grande! Wolfgang aprova.",
                WX78 = "PRIMITIVO. BARULHENTO. ACEITÁVEL",
                WICKERBOTTOM = "Uma aplicação bastante grosseira das artes pirotécnicas.",
                WILLOW = "Um isqueiro com ambição.",
            },
        },
        spellgun_revolver =
        {
            name = "Seis-Engrenagens",
            recipe_desc = "Seis tiros, uma dúzia de engrenagens. Verdadeiramente revolucionário.",
            describe = "Não para de girar.",
            quotes =
            {
                WALTER = "ISSO sim é uma arma de desbravador de verdade!",
                WX78 = "UMA ARMA COM ENGRENAGENS. FINALMENTE ALGO DE BOM GOSTO",
                WICKERBOTTOM = "Engrenagens, circuitos e uma tábua. Engenhosidade econômica.",
                WAXWELL = "Um mecanismo de relojoaria numa coronha de madeira. Alguém leu minhas anotações.",
            },
        },
        spellgun_repeater =
        {
            name = "Tagarela Umbral",
            recipe_desc = "Tem muito a dizer, e diz bem rápido.",
            describe = "Nunca se cala. Eu também não, suponho.",
            quotes =
            {
                WAXWELL = "Aquelas sombras nunca souberam ouvir.",
                WENDY = "Primeiro sussurra. Depois grita.",
                WILLOW = "Opa, ela zumbe quando fica brava.",
                WX78 = "CADÊNCIA DE TIRO: EXCELENTE. PERDA DE SANIDADE: IRRELEVANTE",
            },
        },
        spellgun_lunarrifle =
        {
            name = "Tiro à Lua",
            recipe_desc = "Mire na lua. Acerte em tudo pelo caminho.",
            describe = "Uma aposta louca. Mas certeira.",
            quotes =
            {
                WALTER = "Mira na lua, Woby! Mesmo se a gente errar, acerta... todo o resto.",
                WICKERBOTTOM = "O vidro lunar faz um cano notavelmente reto.",
                WAXWELL = "Credo. Está brilhando para mim.",
                WORMWOOD = "Pau comprido e brilhante. Vai longe. Atravessa tudo.",
                WX78 = "INSTRUMENTO LUNAR DE PRECISÃO. NÃO OLHAR DENTRO DO CANO",
            },
        },
    },
}

-- Код языка игры (LOC.GetLocaleCode) -> язык мода
L.FROM_LOCALE =
{
    en = "en", ru = "ru", fr = "fr", pt = "pt", br = "pt",
    zh = "zh", zhr = "zh", zht = "zh", chs = "zh", cht = "zh",
}

return L
