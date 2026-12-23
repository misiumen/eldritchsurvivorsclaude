extends RefCounted
# Definicje: paleta, przeciwnicy, przedmioty. Sama treść, zero logiki.

const INK := Color("15120f")
const PAPER := Color("dccba4")
const PAPER_DARK := Color("b9a67d")
const SEPIA := Color("6b5637")
const BLOOD := Color("8c2a1f")
const MYTHOS := Color("6dffad")
const VIOLET := Color("9a5cff")
const BRASS := Color("c9a14a")

# Typy obrażeń: fiz, mag, tru, ogn, ele, psy. `res` to odporność (ujemna = podatność).
const ENEMIES := {
	"kultysta": {"nazwa": "Kultysta", "hp": 14.0, "speed": 2.7, "dmg": 8.0, "r": 0.42, "xp": 1, "mass": 1.0, "res": {"psy": 0.25}},
	"pies": {"nazwa": "Zdziczały pies", "hp": 8.0, "speed": 5.6, "dmg": 6.0, "r": 0.5, "xp": 1, "mass": 0.6, "res": {"ogn": -0.3}},
	"ghul": {"nazwa": "Ghul", "hp": 62.0, "speed": 1.9, "dmg": 16.0, "r": 0.62, "xp": 5, "mass": 3.0, "res": {"fiz": 0.3, "tru": 0.6, "ogn": -0.5}},
	"zwid": {"nazwa": "Zwid", "hp": 1.0, "speed": 3.3, "dmg": 0.0, "r": 0.42, "xp": 0, "mass": 0.5, "res": {}},
}

const ITEMS := {
	"rewolwer": {
		"rodzaj": "BROŃ", "nazwa": "Rewolwer Legrasse’a", "max": 8,
		"opis": [
			"Służbowy sześciostrzałowiec z Nowego Orleanu. Sam szuka najbliższego celu; po sześciu strzałach trzeba ładować bęben.",
			"Proch z własnej elaboracji. Kule biją o ćwierć mocniej.",
			"Pociski w twardym płaszczu przechodzą na wylot przez jednego przeciwnika.",
			"Ładownik księżycowy. Bęben wraca do pracy o ćwierć szybciej.",
			"Dłuższa lufa. Obrażenia rosną o blisko jedną trzecią.",
			"Szósta kula. Ostatni nabój w bębnie uderza z potrójną siłą.",
			"Spiłowany spust. Strzały padają o jedną piątą gęściej.",
			"Robota rusznikarza z Arkham. Jeszcze jedno przebicie i mocniejszy ładunek.",
		],
	},
	"busola": {
		"rodzaj": "ARTEFAKT", "nazwa": "Busola ze szkunera „Alert”", "max": 3,
		"opis": [
			"Igła nie wskazuje północy, tylko to, co zostało po zabitych. Ślady zbierasz z większej odległości.",
			"Igła drży już z daleka. Zasięg zbierania rośnie ponownie.",
			"Ślady same ciągną do dłoni z drugiego końca pola.",
		],
	},
	"metronom": {
		"rodzaj": "ARTEFAKT", "nazwa": "Metronom z Rue d’Auseil", "max": 3,
		"opis": [
			"Tyka szybciej, niż powinien. Przeładowanie i wszystkie czasy odnowienia skracają się.",
			"Wahadło gubi takty na twoją korzyść. Odnowienia krótsze.",
			"Nie da się go już zatrzymać. Odnowienia jeszcze krótsze.",
		],
	},
	"znak": {
		"rodzaj": "ARTEFAKT", "nazwa": "Pięcioramienny kamień", "max": 3,
		"opis": [
			"Szarozielony steatyt z wyrytą gwiazdą. Po każdej ranie chroni cię o chwilę dłużej.",
			"Kamień grzeje dłoń, gdy coś jest blisko. Niewrażliwość po trafieniu trwa dłużej.",
			"To, co na ciebie poluje, cofa się przed nim. Najdłuższa ochrona.",
		],
	},
	"dziennik": {
		"rodzaj": "ARTEFAKT", "nazwa": "Notatnik doktora Willetta", "max": 3,
		"opis": [
			"Trzeźwe, lekarskie zapiski kogoś, kto widział i nie oszalał. Tracisz mniej poczytalności.",
			"Marginesy pełne rad, jak nie patrzeć za długo. Poczytalność ubywa wolniej.",
			"Znasz go na pamięć. Umysł trzyma się najdłużej.",
		],
	},
	"laudanum": {
		"rodzaj": "ŚRODEK", "nazwa": "Flakon laudanum", "max": 99,
		"opis": ["Kilka kropli na cukier. Przywraca zdrowie i odrobinę spokoju."],
	},
}

const INVESTIGATORS := {
	"legrasse": {
		"nazwa": "John Raymond Legrasse", "tytul": "Inspektor policji, Nowy Orlean",
		"akta": "W 1907 roku rozbił na bagnach zgromadzenie, o którym do dziś nie chce mówić. Od tamtej pory rozpoznaje ten śpiew z daleka.",
		"bron": "Rewolwer sześciostrzałowy", "styl": "Walka na dystans. Sześć strzałów, potem bęben.",
	},
	"mercer": {
		"nazwa": "Silas Mercer", "tytul": "Kamieniarz z Aylesbury",
		"akta": "Akta w opracowaniu. Dostępny w pełnej wersji.",
		"bron": "Młot dwuręczny", "styl": "—",
	},
}
