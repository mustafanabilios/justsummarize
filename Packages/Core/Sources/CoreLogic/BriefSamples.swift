import Foundation

/// Bundled brief and bulletin for UI tests and App Store screenshots only. The science is real; the
/// bulletin is invented and names no real outlet.
public enum BriefSamples {
    private static func row(_ key: String, _ language: String) -> String {
        let index = NewsEdition.languages.firstIndex(of: language) ?? 0
        return table[key]?[index] ?? key
    }

    public static func brief(language: String) -> Brief {
        let code = NewsEdition.language(for: language)
        let t = { row($0, code) }
        let line = { (key: String, sources: [Int]) in BriefLine(text: t(key), sources: sources) }
        return Brief(
            kind: .topic, title: t("title"), takeaway: t("take"),
            quick: [line("q1", [1]), line("q2", [1, 2]), line("q3", [2]), line("q4", [3])],
            sections: [BriefSection(title: t("s1"), points: [line("s1a", [1]), line("s1b", [2]), line("s1c", [1, 2])]),
                       BriefSection(title: t("s2"), points: [line("s2a", [2]), line("s2b", [2, 3])])],
            traps: [line("t1", [2]), line("t2", [1])],
            questions: [BriefQuestion(question: t("x"), answer: t("y"), sources: [2])],
            sources: [BriefSource(title: "Photosynthesis", url: "https://en.wikipedia.org/wiki/Photosynthesis", publisher: "Wikipedia"),
                      BriefSource(title: "Calvin cycle", url: "https://en.wikipedia.org/wiki/Calvin_cycle", publisher: "Wikipedia"),
                      BriefSource(title: "Limiting factor", url: "https://en.wikipedia.org/wiki/Limiting_factor", publisher: "Wikipedia")],
            language: language)
    }

    /// A story from its beginning to its newest event.
    public static func story(language: String) -> Brief {
        let code = NewsEdition.language(for: language)
        let t = { row($0, code) }
        let line = { (key: String, sources: [Int]) in BriefLine(text: t(key), sources: sources) }
        return Brief(
            kind: .story, title: t("m0"), takeaway: t("mt"),
            quick: [line("mq1", [1]), line("mq2", [2]), line("mq3", [1, 3])],
            timeline: (1...6).map { BriefLine(text: t("m\($0)"), sources: [$0 < 5 ? 1 : 3], date: t("m\($0)d")) },
            latest: [BriefLine(text: t("m7"), sources: [3], date: "2024-06-25")],
            sources: [BriefSource(title: "Moon landing", url: "https://en.wikipedia.org/wiki/Moon_landing", publisher: "Wikipedia"),
                      BriefSource(title: "Lunar water", url: "https://en.wikipedia.org/wiki/Lunar_water", publisher: "Wikipedia"),
                      BriefSource(title: "Chang'e 6", url: "https://en.wikipedia.org/wiki/Chang%27e_6", publisher: "Wikipedia")],
            language: language)
    }

    /// A word or title from the samples, for the tour's drawings.
    public static func text(_ key: String, language: String) -> String { row(key, NewsEdition.language(for: language)) }

    public static func edition(language: String, field: NewsField) -> NewsEdition {
        let code = NewsEdition.language(for: language)
        let t = { row($0, code) }
        let source = [BriefSource(title: "Sample source", url: "https://example.com/news", publisher: "Example Wire")]
        return NewsEdition(id: "sample-\(code)-\(field.rawValue)", field: field, language: code, title: t("n0"), intro: t("ni"),
                           stories: ["n1", "n2", "n3"].map { NewsStory(title: t($0), text: t($0 + "t"), sources: source) },
                           close: t("nc"), studio: false)
    }

    private static let table: [String: [String]] = [
        "title": [
            "Photosynthesis",
            "البناء الضوئي",
            "Fotosíntesis",
            "Photosynthèse",
            "Photosynthese",
            "Fotossíntese",
        ],
        "take": [
            "Plants turn light, water and carbon dioxide into sugar, and release the oxygen we breathe.",
            "تحوّل النباتات الضوء والماء وثاني أكسيد الكربون إلى سكر، وتطلق الأكسجين الذي نتنفسه.",
            "Las plantas convierten luz, agua y dióxido de carbono en azúcar y liberan el oxígeno que respiramos.",
            "Les plantes transforment lumière, eau et dioxyde de carbone en sucre et libèrent l’oxygène que nous respirons.",
            "Pflanzen machen aus Licht, Wasser und Kohlendioxid Zucker und setzen den Sauerstoff frei, den wir atmen.",
            "As plantas transformam luz, água e gás carbônico em açúcar e liberam o oxigênio que respiramos.",
        ],
        "q1": [
            "Equation: 6 CO₂ + 6 H₂O → C₆H₁₂O₆ + 6 O₂.",
            "المعادلة: ماء + ثاني أكسيد الكربون + ضوء ← سكر + أكسجين.",
            "Ecuación: 6 CO₂ + 6 H₂O → C₆H₁₂O₆ + 6 O₂.",
            "Équation : 6 CO₂ + 6 H₂O → C₆H₁₂O₆ + 6 O₂.",
            "Gleichung: 6 CO₂ + 6 H₂O → C₆H₁₂O₆ + 6 O₂.",
            "Equação: 6 CO₂ + 6 H₂O → C₆H₁₂O₆ + 6 O₂.",
        ],
        "q2": [
            "Place: the chloroplast. Light reactions in the thylakoid membrane, the Calvin cycle in the stroma.",
            "المكان: البلاستيدة الخضراء. التفاعلات الضوئية في غشاء الثايلاكويد، ودورة كالفن في الستروما.",
            "Lugar: el cloroplasto. Fase luminosa en la membrana tilacoide, ciclo de Calvin en el estroma.",
            "Lieu : le chloroplaste. Phase claire dans la membrane des thylakoïdes, cycle de Calvin dans le stroma.",
            "Ort: der Chloroplast. Lichtreaktion in der Thylakoidmembran, Calvin-Zyklus im Stroma.",
            "Local: o cloroplasto. Fase clara na membrana do tilacoide, ciclo de Calvin no estroma.",
        ],
        "q3": [
            "The oxygen comes from water, not from carbon dioxide.",
            "يأتي الأكسجين من الماء، لا من ثاني أكسيد الكربون.",
            "El oxígeno viene del agua, no del dióxido de carbono.",
            "L’oxygène vient de l’eau, pas du dioxyde de carbone.",
            "Der Sauerstoff stammt aus dem Wasser, nicht aus dem Kohlendioxid.",
            "O oxigênio vem da água, não do gás carbônico.",
        ],
        "q4": [
            "Limits: light, carbon dioxide and temperature. The scarcest one sets the pace.",
            "العوامل المحدِّدة: الضوء وثاني أكسيد الكربون والحرارة. أقلها توفرًا يحدد السرعة.",
            "Límites: luz, dióxido de carbono y temperatura. El más escaso marca el ritmo.",
            "Limites : lumière, dioxyde de carbone et température. Le plus rare fixe le rythme.",
            "Grenzen: Licht, Kohlendioxid und Temperatur. Der knappste Faktor bestimmt das Tempo.",
            "Limites: luz, gás carbônico e temperatura. O mais escasso dita o ritmo.",
        ],
        "s1": [
            "Light reactions",
            "التفاعلات الضوئية",
            "Fase luminosa",
            "Phase claire",
            "Lichtreaktion",
            "Fase clara",
        ],
        "s1a": [
            "Chlorophyll absorbs red and blue light best and reflects green.",
            "يمتص الكلوروفيل الضوء الأحمر والأزرق أكثر، ويعكس الأخضر.",
            "La clorofila absorbe mejor el rojo y el azul y refleja el verde.",
            "La chlorophylle absorbe surtout le rouge et le bleu et réfléchit le vert.",
            "Chlorophyll absorbiert vor allem Rot und Blau und reflektiert Grün.",
            "A clorofila absorve melhor o vermelho e o azul e reflete o verde.",
        ],
        "s1b": [
            "Water is split, giving oxygen, protons and electrons.",
            "ينشطر الماء فينتج الأكسجين والبروتونات والإلكترونات.",
            "El agua se rompe y da oxígeno, protones y electrones.",
            "L’eau est scindée en oxygène, protons et électrons.",
            "Wasser wird gespalten: Sauerstoff, Protonen und Elektronen.",
            "A água é quebrada em oxigênio, prótons e elétrons.",
        ],
        "s1c": [
            "Products: ATP and NADPH, which drive the next stage.",
            "النواتج: ATP وNADPH، وهما ما يشغّل المرحلة التالية.",
            "Productos: ATP y NADPH, que impulsan la fase siguiente.",
            "Produits : ATP et NADPH, qui alimentent l’étape suivante.",
            "Produkte: ATP und NADPH, die den nächsten Schritt antreiben.",
            "Produtos: ATP e NADPH, que movem a etapa seguinte.",
        ],
        "s2": [
            "Calvin cycle",
            "دورة كالفن",
            "Ciclo de Calvin",
            "Cycle de Calvin",
            "Calvin-Zyklus",
            "Ciclo de Calvin",
        ],
        "s2a": [
            "Key enzyme: RuBisCO fixes carbon dioxide onto RuBP.",
            "الإنزيم الأساسي: يثبّت RuBisCO ثاني أكسيد الكربون على RuBP.",
            "Enzima clave: RuBisCO fija el dióxido de carbono en la RuBP.",
            "Enzyme clé : la RuBisCO fixe le dioxyde de carbone sur le RuBP.",
            "Schlüsselenzym: RuBisCO bindet Kohlendioxid an RuBP.",
            "Enzima-chave: a RuBisCO fixa o gás carbônico na RuBP.",
        ],
        "s2b": [
            "Three turns make one G3P, using 9 ATP and 6 NADPH.",
            "ثلاث دورات تنتج جزيء G3P واحدًا، وتستهلك 9 ATP و6 NADPH.",
            "Tres vueltas dan un G3P y gastan 9 ATP y 6 NADPH.",
            "Trois tours donnent un G3P et consomment 9 ATP et 6 NADPH.",
            "Drei Umläufe ergeben ein G3P und kosten 9 ATP und 6 NADPH.",
            "Três voltas geram um G3P e gastam 9 ATP e 6 NADPH.",
        ],
        "t1": [
            "The Calvin cycle needs no light itself, but it stops without ATP and NADPH.",
            "دورة كالفن لا تحتاج الضوء مباشرة، لكنها تتوقف من دون ATP وNADPH.",
            "El ciclo de Calvin no usa luz directamente, pero se detiene sin ATP ni NADPH.",
            "Le cycle de Calvin n’utilise pas directement la lumière, mais il s’arrête sans ATP ni NADPH.",
            "Der Calvin-Zyklus braucht selbst kein Licht, stoppt aber ohne ATP und NADPH.",
            "O ciclo de Calvin não usa luz diretamente, mas para sem ATP e NADPH.",
        ],
        "t2": [
            "Plants respire too, day and night.",
            "النباتات تتنفس أيضًا، ليلًا ونهارًا.",
            "Las plantas también respiran, de día y de noche.",
            "Les plantes respirent aussi, jour et nuit.",
            "Auch Pflanzen atmen, Tag und Nacht.",
            "As plantas também respiram, dia e noite.",
        ],
        "x": [
            "A leaf is given water labelled with ¹⁸O. Where does the label appear?",
            "سُقيت ورقة بماء موسوم بنظير ¹⁸O. أين يظهر الوسم؟",
            "Una hoja recibe agua marcada con ¹⁸O. ¿Dónde aparece la marca?",
            "Une feuille reçoit de l’eau marquée au ¹⁸O. Où retrouve-t-on le marqueur ?",
            "Ein Blatt erhält mit ¹⁸O markiertes Wasser. Wo taucht die Markierung auf?",
            "Uma folha recebe água marcada com ¹⁸O. Onde a marca aparece?",
        ],
        "y": [
            "In the oxygen gas, because water is what is split.",
            "في غاز الأكسجين، لأن الماء هو الذي ينشطر.",
            "En el oxígeno gaseoso, porque lo que se rompe es el agua.",
            "Dans le dioxygène, car c’est l’eau qui est scindée.",
            "Im Sauerstoffgas, denn gespalten wird das Wasser.",
            "No gás oxigênio, porque é a água que é quebrada.",
        ],
        "n0": [
            "Seas, seeds and a longer day",
            "بحار وبذور ويوم أطول",
            "Mares, semillas y un día más largo",
            "Mers, graines et un jour plus long",
            "Meere, Samen und ein längerer Tag",
            "Mares, sementes e um dia mais longo",
        ],
        "ni": [
            "Good morning. A new map of the deep sea leads this briefing.",
            "صباح الخير. خريطة جديدة لأعماق البحر تتصدر هذه النشرة.",
            "Buenos días. Un nuevo mapa del mar profundo abre este boletín.",
            "Bonjour. Une nouvelle carte des grands fonds ouvre ce journal.",
            "Guten Morgen. Eine neue Karte der Tiefsee eröffnet diese Ausgabe.",
            "Bom dia. Um novo mapa do mar profundo abre este boletim.",
        ],
        "n1": [
            "A new map of the deep sea",
            "خريطة جديدة لأعماق البحر",
            "Un nuevo mapa del mar profundo",
            "Une nouvelle carte des grands fonds",
            "Eine neue Karte der Tiefsee",
            "Um novo mapa do mar profundo",
        ],
        "n1t": [
            "Researchers have published a detailed map of a stretch of ocean floor that had only been sketched before. It shows ridges and valleys that steer deep currents, which matters for forecasting how heat moves around the planet.",
            "نشر باحثون خريطة مفصلة لجزء من قاع المحيط لم يكن معروفًا إلا بخطوط عامة. تُظهر الخريطة مرتفعات وأودية توجّه التيارات العميقة، وهو ما يهم في توقع حركة الحرارة حول الكوكب.",
            "Un equipo ha publicado un mapa detallado de un tramo del fondo oceánico del que solo había esbozos. Muestra crestas y valles que guían las corrientes profundas, clave para prever cómo se mueve el calor.",
            "Des chercheurs publient la carte détaillée d’une zone du fond océanique jusque-là à peine esquissée. Elle montre des crêtes et des vallées qui guident les courants profonds, utile pour prévoir le trajet de la chaleur.",
            "Forschende haben eine genaue Karte eines Stücks Meeresboden veröffentlicht, das bisher nur grob bekannt war. Sie zeigt Rücken und Täler, die Tiefenströme lenken und damit den Weg der Wärme.",
            "Pesquisadores publicaram um mapa detalhado de um trecho do fundo do oceano antes só esboçado. Ele mostra cristas e vales que guiam correntes profundas, algo útil para prever o caminho do calor.",
        ],
        "n2": [
            "Seed banks join forces",
            "بنوك البذور توحّد جهودها",
            "Los bancos de semillas se unen",
            "Les banques de graines s’unissent",
            "Samenbanken tun sich zusammen",
            "Bancos de sementes unem forças",
        ],
        "n2t": [
            "Several seed banks will keep copies of each other’s collections. The aim is simple: if one store is lost, its crops are not.",
            "ستحتفظ عدة بنوك بذور بنسخ من مجموعات بعضها. الهدف بسيط: إن فُقد مخزن فلن تُفقد محاصيله.",
            "Varios bancos de semillas guardarán copias de las colecciones ajenas. La idea es simple: si se pierde un almacén, no se pierden sus cultivos.",
            "Plusieurs banques de graines conserveront des copies de leurs collections. L’idée est simple : si un site disparaît, ses cultures restent.",
            "Mehrere Samenbanken bewahren künftig Kopien der Sammlungen der anderen auf. Geht ein Lager verloren, bleiben seine Sorten erhalten.",
            "Vários bancos de sementes guardarão cópias das coleções uns dos outros. Se um acervo se perder, suas culturas continuam.",
        ],
        "n3": [
            "Why days are getting longer",
            "لماذا تطول الأيام",
            "Por qué los días se alargan",
            "Pourquoi les jours s’allongent",
            "Warum die Tage länger werden",
            "Por que os dias ficam mais longos",
        ],
        "n3t": [
            "The Moon slows the Earth’s spin a little, and each century the day grows by about two thousandths of a second. Nobody will notice, except the people who keep the world’s clocks.",
            "يبطئ القمر دوران الأرض قليلًا، فيطول اليوم كل قرن بنحو جزأين من ألف من الثانية. لن يلاحظ أحد ذلك، إلا القائمون على ساعات العالم.",
            "La Luna frena un poco el giro de la Tierra y cada siglo el día crece unas dos milésimas de segundo. Nadie lo notará, salvo quienes cuidan los relojes del mundo.",
            "La Lune ralentit un peu la rotation de la Terre : chaque siècle, le jour gagne environ deux millièmes de seconde. Seuls les gardiens de l’heure le remarqueront.",
            "Der Mond bremst die Erde ein wenig, pro Jahrhundert wächst der Tag um etwa zwei Tausendstel Sekunden. Merken werden es nur die Hüter der Weltzeit.",
            "A Lua freia um pouco a rotação da Terra e, a cada século, o dia cresce cerca de dois milésimos de segundo. Só notará quem cuida dos relógios do mundo.",
        ],
        "m0": [
            "Exploring the Moon",
            "استكشاف القمر",
            "La exploración de la Luna",
            "L’exploration de la Lune",
            "Die Erkundung des Mondes",
            "A exploração da Lua",
        ],
        "mt": [
            "Sixty years after the first landing, the race has moved to the Moon’s south pole and far side.",
            "بعد ستين عامًا على أول هبوط، انتقل السباق إلى القطب الجنوبي للقمر وجانبه البعيد.",
            "Sesenta años después del primer alunizaje, la carrera se ha movido al polo sur y a la cara oculta.",
            "Soixante ans après le premier alunissage, la course se joue au pôle Sud et sur la face cachée.",
            "Sechzig Jahre nach der ersten Landung zielt das Rennen auf den Südpol und die Rückseite des Mondes.",
            "Sessenta anos após o primeiro pouso, a corrida mira o polo sul e o lado oculto da Lua.",
        ],
        "mq1": [
            "Twelve people have walked on the Moon, all between 1969 and 1972.",
            "سار على القمر 12 إنسانًا، كلهم بين 1969 و1972.",
            "Doce personas han caminado en la Luna, todas entre 1969 y 1972.",
            "Douze personnes ont marché sur la Lune, toutes entre 1969 et 1972.",
            "Zwölf Menschen waren auf dem Mond, alle zwischen 1969 und 1972.",
            "Doze pessoas caminharam na Lua, todas entre 1969 e 1972.",
        ],
        "mq2": [
            "The south pole matters because its shadowed craters hold water ice.",
            "تأتي أهمية القطب الجنوبي من جليد الماء في فوهاته المظللة.",
            "El polo sur importa porque sus cráteres en sombra guardan hielo de agua.",
            "Le pôle Sud compte car ses cratères à l’ombre renferment de la glace d’eau.",
            "Der Südpol zählt, weil seine schattigen Krater Wassereis bergen.",
            "O polo sul importa porque suas crateras sombreadas guardam gelo de água.",
        ],
        "mq3": [
            "Five countries have made soft landings: the Soviet Union, the United States, China, India and Japan.",
            "خمس دول هبطت بسلام: الاتحاد السوفييتي والولايات المتحدة والصين والهند واليابان.",
            "Cinco países han alunizado con suavidad: la Unión Soviética, Estados Unidos, China, India y Japón.",
            "Cinq pays s’y sont posés en douceur : l’Union soviétique, les États-Unis, la Chine, l’Inde et le Japon.",
            "Fünf Länder landeten weich: die Sowjetunion, die USA, China, Indien und Japan.",
            "Cinco países pousaram suavemente: União Soviética, Estados Unidos, China, Índia e Japão.",
        ],
        "m1d": [
            "1959",
            "1959",
            "1959",
            "1959",
            "1959",
            "1959",
        ],
        "m2d": [
            "1966",
            "1966",
            "1966",
            "1966",
            "1966",
            "1966",
        ],
        "m3d": [
            "1969",
            "1969",
            "1969",
            "1969",
            "1969",
            "1969",
        ],
        "m4d": [
            "1972",
            "1972",
            "1972",
            "1972",
            "1972",
            "1972",
        ],
        "m5d": [
            "2019",
            "2019",
            "2019",
            "2019",
            "2019",
            "2019",
        ],
        "m6d": [
            "2023",
            "2023",
            "2023",
            "2023",
            "2023",
            "2023",
        ],
        "m1": [
            "Luna 2 becomes the first spacecraft to reach the Moon.",
            "«لونا 2» أول مركبة تصل إلى القمر.",
            "Luna 2 es la primera nave en llegar a la Luna.",
            "Luna 2 est le premier engin à atteindre la Lune.",
            "Luna 2 erreicht als erste Sonde den Mond.",
            "A Luna 2 é a primeira nave a chegar à Lua.",
        ],
        "m2": [
            "Luna 9 makes the first soft landing.",
            "«لونا 9» تنفّذ أول هبوط سلس.",
            "Luna 9 logra el primer alunizaje suave.",
            "Luna 9 réussit le premier atterrissage en douceur.",
            "Luna 9 gelingt die erste weiche Landung.",
            "A Luna 9 faz o primeiro pouso suave.",
        ],
        "m3": [
            "Apollo 11: Neil Armstrong and Buzz Aldrin walk on the surface.",
            "«أبولو 11»: نيل أرمسترونغ وباز ألدرين يسيران على السطح.",
            "Apolo 11: Neil Armstrong y Buzz Aldrin caminan por la superficie.",
            "Apollo 11 : Neil Armstrong et Buzz Aldrin marchent sur le sol.",
            "Apollo 11: Neil Armstrong und Buzz Aldrin betreten die Oberfläche.",
            "Apollo 11: Neil Armstrong e Buzz Aldrin caminham na superfície.",
        ],
        "m4": [
            "Apollo 17 brings the last crewed landing.",
            "«أبولو 17» آخر هبوط مأهول.",
            "Apolo 17, el último alunizaje tripulado.",
            "Apollo 17, le dernier alunissage habité.",
            "Apollo 17 ist die letzte bemannte Landung.",
            "Apollo 17 é o último pouso tripulado.",
        ],
        "m5": [
            "Chang’e 4 lands on the far side, a first.",
            "«تشانغ آه 4» تهبط على الجانب البعيد لأول مرة.",
            "Chang’e 4 aluniza en la cara oculta, por primera vez.",
            "Chang’e 4 se pose sur la face cachée, une première.",
            "Chang’e 4 landet als Erste auf der Rückseite.",
            "A Chang’e 4 pousa no lado oculto, algo inédito.",
        ],
        "m6": [
            "Chandrayaan-3 lands near the south pole.",
            "«تشاندرايان 3» تهبط قرب القطب الجنوبي.",
            "Chandrayaan-3 aluniza cerca del polo sur.",
            "Chandrayaan-3 se pose près du pôle Sud.",
            "Chandrayaan-3 landet nahe dem Südpol.",
            "A Chandrayaan-3 pousa perto do polo sul.",
        ],
        "m7": [
            "Chang’e 6 returns with the first samples from the far side.",
            "«تشانغ آه 6» تعود بأول عينات من الجانب البعيد.",
            "Chang’e 6 regresa con las primeras muestras de la cara oculta.",
            "Chang’e 6 rapporte les premiers échantillons de la face cachée.",
            "Chang’e 6 bringt die ersten Proben von der Rückseite zurück.",
            "A Chang’e 6 volta com as primeiras amostras do lado oculto.",
        ],
        "nc": [
            "That is the briefing.",
            "كانت هذه نشرتكم.",
            "Hasta aquí el boletín.",
            "C’était l’essentiel.",
            "Das war der Überblick.",
            "Esse foi o boletim.",
        ],
    ]
}
