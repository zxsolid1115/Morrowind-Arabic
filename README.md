<div dir="rtl">

# تعريب Morrowind على OpenMW

هذا تعريب لعبة Morrowind، وهو تعريب بالذكاء الاصطناعي (AI) بالكامل، وعن طريق Claude.

تعريب كامل للعبة مع Tribunal و Bloodmoon: الحوارات، القوائم، الأغراض، المذكرة، وأكثر من 550 كتاب وورقة. ومعه مود يخليك تتنقل بين العربي والإنجليزي وأنت تلعب.

**النسخة:** 3.6

> **مهم:** لازم يكون عندك **[OpenMW](https://openmw.org)** نسخة 0.51، وهو مجاني. التعريب ما يشتغل على اللعبة بدونه.

## التحميل
**[اضغط هنا وحمّل التعريب v3.6](https://github.com/zxsolid1115/Morrowind-Arabic/releases/download/v3.6/Morrowind-Arabic-OpenMW-v3.6.zip)**

> **تنبيه: التحميل فقط من الـ [Releases](https://github.com/zxsolid1115/Morrowind-Arabic/releases/latest).** لا تحمّل من زر **Code** الأخضر، ولا من ملفات **Source code**.

**وين الـ Releases؟** على يمين الصفحة في الكمبيوتر، وبالجوال انزل تحت لين تلقاها:

![مكان التحميل من الـ Releases](screenshots/how-to-download.png)

على الإكس بوكس؟ [الملف والتعليمات هنا](#التركيب-على-الإكس-بوكس-وضع-المطور).

**الجديد في 3.6:** سطور الحوار العربية تبقى مرتبة لو كبّرت الواجهة، ولوحة L تتبع كل رد في الحوار. إذا مركّب نسخة قديمة باللانشر، حمّل الجديدة وشغّل لانشرها واضغط «تثبيت / إصلاح التعريب».

## التنقل بين العربي والإنجليزي
| الزر | وش يسوي |
|---|---|
| **U** | يقلب الحوارات بين العربي والإنجليزي |
| **L** | يطلع لوحة فيها الأصل الإنجليزي: آخر كلام في الحوار، الأغراض، الكتب، المذكرة، واسم الشي اللي تطالع فيه |
| **,** و **.** | يقلبون صفحات اللوحة |

في الذراع: ضغطة العصا اليمنى مثل U، وضغطة العصا اليسرى مثل L.

بعد ما تضغط U، اضغط على أي موضوع مرة عشان تتحدث القائمة، وبعدها اختر موضوعك. الكلام القديم اللي على الشاشة ما يتغير.

### استعراض الخاصية

**المذكرة بالعربي مثل ما تطلع في اللعبة**

![المذكرة بالعربي](screenshots/mod-1-journal-arabic.jpg)

**بعد ما تضغط L: نفس الصفحة، والأصل الإنجليزي على الجنب**

![المذكرة مع الأصل الإنجليزي](screenshots/mod-2-journal-english.jpg)

**زر L في الشنطة: اسم كل غرض بالإنجليزي والعربي، ومعه نوعه ووزنه وتأثيره**

![الأغراض بالإنجليزي والعربي](screenshots/mod-3-items-english.jpg)

## صور من اللعبة

**الحوارات**

![الحوارات](screenshots/01-dialogue.jpg)

**المواضيع والردود**

![المواضيع والردود](screenshots/02-topics.jpg)

**معلومات الأغراض**

![معلومات الأغراض](screenshots/03-item-info.jpg)

**الشنطة**

![الشنطة](screenshots/04-inventory.jpg)

**اللفائف والسحر**

![اللفائف والسحر](screenshots/05-scroll-info.jpg)

## المتطلبات
- **OpenMW** نسخة 0.51.
- لعبة **Morrowind** الأصلية بالإنجليزي مع Tribunal و Bloodmoon، من **ستيم أو GOG**.
- تكون شغلت اللعبة من OpenMW مرة وحدة على الأقل.

## التركيب باللانشر
1. حمّل الملف، وهو ملف مضغوط (zip).
2. **قبل ما تفكه:** كلك يمين على الملف المضغوط، ثم **Properties (خصائص)**، وحط صح على **Unblock (إلغاء الحظر)** تحت، ثم **OK**. إذا ما لقيت هالخيار، كمّل عادي.
3. كلك يمين على الملف، ثم **Extract All (استخراج الكل)**. لا تشغل اللانشر من داخل الملف المضغوط.
4. سكّر اللعبة ولانشر OpenMW، وادخل المجلد اللي طلع لك، واضغط دبل كلك على `لانشر التعريب.bat`.
5. اضغط «تثبيت / إصلاح التعريب»، وبعدها «تشغيل اللعبة»، وابدأ لعبة جديدة.

### إذا الويندوز منع اللانشر
- **رسالة Windows protected your PC:** اضغط **More info**، ثم **Run anyway**.
- **حظر من Smart App Control:** احذف المجلد اللي فكيته، وسوّ خطوة **Unblock** على الملف المضغوط، وفكه من جديد.
- **لسا محظور؟** ركّبه يدوي بالطريقة اللي تحت، ما تحتاج اللانشر.

## التركيب اليدوي
1. انسخ مجلد `files` إلى مكان ثابت ما راح تحذفه، وسمّه مثلا `MorrowindArabic`.
2. افتح **OpenMW Launcher**، وادخل **Data Files** ثم **Data Directories**، واضغط **Append** واختر المجلد.
3. ادخل **Content Files**، وحط صح على `LangSwap.omwscripts` و `Morrowind_Arabic.esp` و `Morrowind_Arabic_UI.esp`.
4. في نفس الصفحة فوق على اليمين، غيّر اللغة من **English** إلى **Russian**. لا تستغرب، هذا اللي يخلي الحروف العربية تشتغل، واللعبة ما تصير روسي.
5. سكّر اللانشر من زر **Close**.
6. افتح المجلد `Documents\My Games\OpenMW`، وافتح `openmw.cfg` بالمفكرة، ودوّر السطر اللي يبدأ بـ `fallback=Fonts_Font_0` وخله كذا (إذا ما لقيته أضفه):

<div dir="ltr">

```
fallback=Fonts_Font_0,ArabicMW
```

</div>

7. في نفس المجلد افتح `settings.cfg` وضيف هذي الأسطر. إذا القسم موجود أصلا، حط الأسطر تحته ولا تكرره. وإذا السطر نفسه موجود، غيّر قيمته بس:

<div dir="ltr">

```ini
[General]
preferred locales = ar,en

[GUI]
font size = 18
subtitles = true

[Windows]
dialogue w = 0.87
dialogue x = 0.065
```

</div>

8. شغّل اللعبة وابدأ لعبة جديدة. إذا كبّرت الواجهة كثير وانقسمت سطور الحوار، وسّع نافذة الحوار بالماوس.

## التركيب على الإكس بوكس (وضع المطور)

**[اضغط هنا وحمّل ملف الإكس بوكس v3.6](https://github.com/zxsolid1115/Morrowind-Arabic/releases/download/v3.6/Morrowind-Arabic-Xbox-v3.6.zip)**

> يحتاج **Xbox Series S أو Series X** على وضع المطور، ومعه [نسخة OpenMW حق الإكس بوكس](https://github.com/caorthann-celt/openmw-UWP). هذي الطريقة لسا ما انجربت على جهاز إكس بوكس فعلي، فإذا جربتها اكتب لنا في Issues وش صار معك.

**قبل التعريب:** لازم تكون اللعبة شغالة عندك بالإنجليزي على الإكس بوكس، وملفاتها في الفلاش داخل `E:\OpenMW\data`. [هذا شرح تركيب اللعبة نفسها (بالإنجليزي)](https://wiki.sternserv.xyz/docs/ports/openmw-guide/).

1. فك الملف المضغوط على الكمبيوتر.
2. شبّك الفلاش بالكمبيوتر، وانسخ عليه مجلد `OpenMW` اللي داخل `1-USB`، ووافق على الدمج. لازم يصير عندك `E:\OpenMW\mods\Arabic\Morrowind_Arabic.esp`.
3. رجّع الفلاش للإكس بوكس، وافتح **Xbox Device Portal** من متصفح الكمبيوتر، وادخل مجلد `LocalState` حق OpenMW.
4. نزّل `openmw.cfg` و `settings.cfg` اللي هناك كنسخة احتياطية، وارفع مكانهم اللي داخل `2-LocalState`.
5. افتح OpenMW، ومن تبويب **Modding** تأكد إن `Morrowind_Arabic.esp` و `Morrowind_Arabic_UI.esp` و `LangSwap.omwscripts` مفعّلة.
6. شغّل اللعبة وابدأ لعبة جديدة.

**أزرار اللغة بالذراع:** ضغطة العصا اليمنى تقلب الحوار بين العربي والإنجليزي، وضغطة العصا اليسرى تطلع لوحة الإنجليزي.

**انتبه:**
- لا تسوي استيراد جديد من **Setup wizard** بعد الرفع، لأنه ممكن يرجّع الخط الإنجليزي ويخرب العربي.
- الإعدادات مضبوطة على دقة 1920x1080. لو اخترت 4K، خل **GUI scaling factor** على 3.
- لو سطور الحوار انقسمت، صغّر **GUI scaling factor** شوي.

**إذا عندك مودات ثانية على الإكس بوكس:** لا ترفع `openmw.cfg` الجاهز، لأنه يلغيها. عدّل ملفك أنت: غيّر سطر `encoding` وسطر `Fonts_Font_0` إلى هذي القيم، وأضف سطر `data` بعد آخر سطر `data`، وأسطر `content` في الأخير:

<div dir="ltr">

```
encoding=win1251
fallback=Fonts_Font_0,ArabicMW
data="E:/OpenMW/mods/Arabic"
content=Morrowind_Arabic.esp
content=Morrowind_Arabic_UI.esp
content=LangSwap.omwscripts
```

</div>

## ملاحظات
- لا ترجّع اللغة في لانشر OpenMW إلى English، بتخرب الحروف العربية.
- أزرار القائمة الرئيسية تبقى إنجليزي لأنها صور.
- اكتب اسم شخصيتك بالإنجليزي، لأن الكتابة العربية بالكيبورد تطلع حروف منفصلة.

## كيف انعمل التعريب
التعريب AI بالكامل. Claude دقق ترجمة الحوارات وصلّح فيها، وترجم الكتب والقوائم والأسماء. ومود التبديل بين اللغتين، والخط العربي، واللانشر، وتركيب العربي داخل اللعبة: كلها سواها Claude بالكامل. إذا لقيت كلمة غلط أو نص مقصوص، افتح Issue وحط صورة.

## الحقوق
حياك، خذ التعريب وانشره وعدل عليه براحتك. بس اذكر حقوقي، واكتب إنك أخذت التعريب مني وعدلت عليه.

**الممنوع:**
- بيع التعريب، سواء الأصلي أو المعدل. التعريب مجاني للكل.
- إضافة فيروسات أو أي ملفات ضارة له.

تعريب من صنع معجبين، وليس رسميا ولا تابعا لـ Bethesda أو لفريق OpenMW. اللعبة وحقوقها لأصحابها، ولازم تملك اللعبة عشان يشتغل. الخط: Amiri و Mystic Cards (رخصة SIL OFL 1.1).

</div>

---

**Morrowind – Arabic translation for OpenMW (v3.6).** Unofficial fan translation of Morrowind, Tribunal and Bloodmoon. **Requires OpenMW 0.51** and the original English game (Steam or GOG). **Download only from [Releases](https://github.com/zxsolid1115/Morrowind-Arabic/releases/latest)**, not from the green Code button. A separate, not yet hardware-tested package is included for the OpenMW port on Xbox Series S|X in Developer Mode. Press **U** in game to switch dialogue between Arabic and English, and **L** to show the original English of dialogue, items, books and the journal. You are welcome to share and modify it: just credit me and mention that your version is based on my translation. Selling it, or adding viruses or other harmful files to it, is not allowed. Made entirely with AI, through Claude. Claude reviewed and corrected the dialogue, translated the books, menus and names, and built the language switch mod, the Arabic font, the engine integration and the launcher.
