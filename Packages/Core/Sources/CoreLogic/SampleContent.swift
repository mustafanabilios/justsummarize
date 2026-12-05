import Foundation

/// The bundled onboarding article and its ready-made result, so the first summary is
/// instant and free on devices without Apple Intelligence.
public enum SampleContent {
    public static func isArabic(_ languageCode: String?) -> Bool { OutputLanguages.isArabic(languageCode) }

    public static func article(languageCode: String?) -> IngestedDocument {
        isArabic(languageCode)
            ? IngestedDocument(kind: .article, title: arabicTitle, text: arabicText)
            : IngestedDocument(kind: .article, title: englishTitle, text: englishText)
    }

    public static func result(languageCode: String?) -> SummaryResult {
        isArabic(languageCode) ? arabicResult : englishResult
    }

    /// The sample article's language, when `text` is that article; otherwise `nil`.
    public static func sampleLanguage(of text: String) -> String? {
        // The opening sentence is enough: a demo may paste only the first paragraph.
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix(String(englishText.prefix(48))) { return "en" }
        if trimmed.hasPrefix(String(arabicText.prefix(40))) { return "ar" }
        return nil
    }

    /// A ready answer to "What is the main argument?" about the sample article.
    public static func answer(languageCode: String?) -> AskAnswer {
        isArabic(languageCode)
            ? AskAnswer(answer: "أن فيض المعلومات مشكلة اختيار لا مشكلة سرعة. حدّد ما تريده من النص أولًا، ثم اختبر فهمك بالشرح والاستدعاء بدل إعادة القراءة.",
                        quotes: ["معظمنا لا يعاني من مشكلة في القراءة، بل من مشكلة في الاختيار."])
            : AskAnswer(answer: "That information overload is a selection problem, not a speed problem. Decide what you need from a text first, then test yourself by explaining and recalling instead of rereading.",
                        quotes: ["Most of us do not have a reading problem. We have a selection problem."])
    }

    /// Ready flashcards for the sample article.
    public static func flashcards(languageCode: String?) -> [FlashcardDraft] {
        isArabic(languageCode)
            ? [FlashcardDraft(question: "ما المشكلة الحقيقية مع فيض المعلومات؟", answer: "مشكلة اختيار، لا مشكلة سرعة قراءة."),
               FlashcardDraft(question: "ما الذي يقوّي الذاكرة أكثر من إعادة القراءة؟", answer: "استدعاء الإجابة قبل النظر في الملاحظات."),
               FlashcardDraft(question: "ما الذي يجب التحقق منه في الأصل دائمًا؟", answer: "الأرقام والجرعات وبنود العقود ومناهج البحث.")]
            : [FlashcardDraft(question: "What is the real problem with information overload?", answer: "Selection, not reading speed."),
               FlashcardDraft(question: "What strengthens memory more than rereading?", answer: "Recalling the answer before looking at your notes."),
               FlashcardDraft(question: "What should always be checked in the original?", answer: "Numbers, doses, contract terms and research methods.")]
    }

    static let englishTitle = "Reading Less, Remembering More"

    static let englishText = """
    Most of us do not have a reading problem. We have a selection problem. Every day brings more articles, reports, newsletters, recordings and saved links than any careful person could finish. The usual response is to read faster, or to skim everything and hope that something sticks. Both approaches treat all material as equally valuable, and that is the mistake.
    A better habit begins before the first paragraph. Ask what you need from the piece. Are you trying to make a decision, learn a skill, check a fact, or simply enjoy good writing? A decision needs the conclusion and the strength of the evidence. A skill needs examples and practice. A fact needs a reliable source. Enjoyment needs time, and no shortcut will improve it.
    Once the purpose is clear, look for the shape of the text. Titles, headings, the opening paragraph and the final one usually reveal what the author is claiming. A two minute preview often shows whether the rest deserves twenty minutes. If it repeats what you already know, you can stop without guilt. If it challenges something you believe, slow down.
    Remembering is a separate task from reading. Highlighting feels productive, but marking a sentence is not the same as understanding it. Close the page and explain the main idea in your own words, as if to a colleague who is short of time. The gaps become obvious immediately. Go back only to fill those gaps.
    Questions help even more. After finishing a section, write one question that it answers. A few days later, try to answer the question before looking at your notes. The effort of recalling information is what strengthens memory. Rereading mostly creates a pleasant sense of familiarity, which is easy to mistake for knowledge.
    Summaries are useful tools in this process, with limits worth respecting. A good summary helps you decide where to spend attention and gives you a map before you enter difficult material. It cannot replace the original when the details matter. Numbers, doses, contract terms and research methods should always be checked at the source. A summary that sounds confident can still leave out the sentence that changes everything.
    Context matters too. A student preparing for an exam, a manager scanning a proposal and a clinician reading a new guideline may open documents of the same length and need completely different things from them. The student wants concepts that connect. The manager wants risks, costs and the next step. The clinician wants the exact recommendation, the group of patients it applies to and how strong the evidence is.
    Finally, protect some reading that has no immediate use. Long essays, novels and unfamiliar subjects build the background that makes every other text easier to understand. Efficiency is valuable because it buys time. Spend part of that time on something that deserves to be read slowly, from the first line to the last.
    The goal is not to read everything. It is to know what is worth your full attention, to understand it well, and to let the rest go.
    """

    static let englishResult = SummaryResult(
        goldenLine: "The goal is not to read everything but to know what deserves your full attention.",
        worthScore: 7,
        worthReason: "Practical habits with clear examples, though some will be familiar.",
        summary: "The article argues that information overload is mainly a selection problem. Define why you are reading, preview the structure before committing, and test memory by explaining and recalling rather than rereading. Summaries help you choose and navigate, but important details belong to the original source.",
        keyPoints: [
            "Decide what you need from a text before reading it.",
            "A two-minute preview shows whether the rest deserves your time.",
            "Explaining in your own words exposes gaps that highlighting hides.",
            "Recalling answers to your own questions strengthens memory.",
            "Always check numbers, doses and terms in the original.",
        ],
        keyTerms: ["Selective reading", "Active recall", "Preview"]
    )

    static let arabicTitle = "اقرأ أقل وتذكّر أكثر"

    static let arabicText = """
    معظمنا لا يعاني من مشكلة في القراءة، بل من مشكلة في الاختيار. فكل يوم يحمل من المقالات والتقارير والنشرات والتسجيلات والروابط المحفوظة ما لا يستطيع قارئ متأنٍّ أن ينهيه. والاستجابة المعتادة هي أن نقرأ أسرع، أو أن نمرّ على كل شيء مرورًا سريعًا ونأمل أن يعلق شيء في الذاكرة. وكلا الأسلوبين يفترض أن كل المواد متساوية في قيمتها، وهنا يكمن الخطأ.
    العادة الأفضل تبدأ قبل الفقرة الأولى. اسأل نفسك: ماذا أريد من هذا النص؟ هل أحاول اتخاذ قرار، أم تعلّم مهارة، أم التحقق من معلومة، أم الاستمتاع بكتابة جميلة؟ القرار يحتاج إلى الخلاصة وإلى قوة الدليل. والمهارة تحتاج إلى أمثلة وتدريب. والمعلومة تحتاج إلى مصدر موثوق. أما المتعة فتحتاج إلى وقت، ولا يوجد طريق مختصر يحسّنها.
    وحين يتضح الهدف، انظر إلى بنية النص. فالعنوان والعناوين الفرعية والفقرة الأولى والأخيرة تكشف غالبًا ما يريد الكاتب قوله. وقد تُظهر لك معاينة مدتها دقيقتان هل يستحق الباقي عشرين دقيقة. فإن كان يكرر ما تعرفه، فتوقف دون شعور بالذنب. وإن كان يخالف أمرًا تؤمن به، فتمهّل.
    التذكّر مهمة مستقلة عن القراءة. التظليل يمنحنا إحساسًا بالإنجاز، لكن وضع علامة على جملة لا يعني فهمها. أغلق الصفحة واشرح الفكرة الرئيسة بكلماتك، كأنك تشرحها لزميل ضيّق الوقت. ستظهر الثغرات فورًا، فارجع إلى النص لسدّها فقط.
    والأسئلة تساعد أكثر. بعد كل قسم اكتب سؤالًا يجيب عنه. وبعد أيام حاول الإجابة قبل النظر في ملاحظاتك. فالجهد المبذول في الاستدعاء هو ما يقوّي الذاكرة، أما إعادة القراءة فتولّد شعورًا مريحًا بالألفة يسهل الخلط بينه وبين المعرفة.
    الملخصات أدوات نافعة في هذه العملية، ولها حدود تستحق الاحترام. فالملخص الجيد يساعدك على تحديد أين تصرف انتباهك، ويعطيك خريطة قبل الدخول في مادة صعبة. لكنه لا يغني عن الأصل حين تكون التفاصيل مهمة. فالأرقام والجرعات وبنود العقود ومناهج البحث يجب التحقق منها دائمًا في المصدر. وقد يبدو الملخص واثقًا وهو يُسقط الجملة التي تغيّر كل شيء.
    وللسياق أثره أيضًا. فالطالب الذي يستعد لاختبار، والمدير الذي يراجع عرضًا، والممارس الصحي الذي يقرأ دليلًا إرشاديًا جديدًا قد يفتحون وثائق بالطول نفسه ويحتاج كل منهم إلى شيء مختلف تمامًا. الطالب يريد مفاهيم مترابطة، والمدير يريد المخاطر والكلفة والخطوة التالية، والممارس يريد نص التوصية والفئة التي تنطبق عليها ومدى قوة الدليل.
    وأخيرًا، احفظ لنفسك قراءة لا نفع مباشرًا لها. فالمقالات الطويلة والروايات والموضوعات غير المألوفة تبني خلفية تجعل كل نص آخر أسهل فهمًا. قيمة الكفاءة أنها تمنحك وقتًا، فاصرف بعضه على ما يستحق أن يُقرأ على مهل من أول سطر إلى آخره.
    ليس الهدف أن تقرأ كل شيء، بل أن تعرف ما يستحق انتباهك الكامل، وأن تفهمه جيدًا، وأن تدع الباقي.
    """

    static let arabicResult = SummaryResult(
        goldenLine: "ليس الهدف أن تقرأ كل شيء، بل أن تعرف ما يستحق انتباهك الكامل.",
        worthScore: 7,
        worthReason: "عادات عملية بأمثلة واضحة، وإن كان بعضها مألوفًا.",
        summary: "يرى المقال أن فيض المعلومات مشكلة اختيار في المقام الأول. حدّد سبب قراءتك، وعاين بنية النص قبل الالتزام به، واختبر ذاكرتك بالشرح والاستدعاء بدل إعادة القراءة. الملخصات تساعدك على الاختيار، لكن التفاصيل المهمة تُراجَع في المصدر.",
        keyPoints: [
            "حدّد ما تريده من النص قبل قراءته.",
            "معاينة لدقيقتين تكشف هل يستحق الباقي وقتك.",
            "الشرح بكلماتك يكشف ثغرات يخفيها التظليل.",
            "استدعاء إجابات أسئلتك يقوّي الذاكرة.",
            "تحقق دائمًا من الأرقام والجرعات والبنود في الأصل.",
        ],
        keyTerms: ["القراءة الانتقائية", "الاستدعاء النشط", "المعاينة"]
    )
}
