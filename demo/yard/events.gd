class_name YardEvents
extends RefCounted
## What can happen to a team out there, as one table. The yard (yard.gd, apply()) carries the results out.
##
## An event: id, at (places, empty = anywhere), text, was (how it is told at home), picks; and if wanted
##   if / not (a flag that must be set / unset), raid (only when something comes tonight), room (spare hours needed),
##   once, story (only with this person, once a game), pic (borrows the picture of another event).
## A pick: b (button), way (what sort of choice, for teams that decide alone), then the result in "win";
##   odds and "lose" when it can go wrong; cost (paid from the store room); who / has (only with this person / this flag).
## A result: say, more, mult, back (hours), hurt (one), hurt_all, hurt_who, fight, tired, noise, calm, flag, drop, until,
##   later, after, home, armor, road, guest, known, tell, skip, luck, rest, rob.

## Which choices each person leans to when nobody at home can be asked.
const NATURE := {
	"seoyeon": ["help", "watch", "flee", "force"],
	"harin": ["flee", "watch", "help", "force"],
	"minjun": ["force", "help", "watch", "flee"],
	"taeo": ["watch", "flee", "help", "force"],
}

const ALL: Array[Dictionary] = [
	# ------------------------------------------------------------ the convenience store
	{"id": "freezer", "at": ["store"], "text": "냉동고 안에서 누가 두드리는 소리가 나. 열어 볼까?", "was": "냉동고 안에서 두드리는 소리가 났다.", "picks": [
		{"b": "연다 · 감염체일 수도 있다", "way": "help", "odds": 0.6, "win": {"say": "사람이었어! 숨겨 둔 통조림을 나눠 주고 갔어.", "more": {"food": 3}}, "lose": {"say": "감염체였어! {who} 좀 다쳤어.", "hurt": 18}},
		{"b": "그냥 둔다", "way": "flee", "win": {"say": "알았어. 건드리지 않을게."}},
		{"who": "seoyeon", "b": "숨소리를 듣고 안다", "way": "help", "win": {"say": "숨소리가 사람이었어. 열어 줬더니 통조림을 잔뜩 나눠 줬어.", "more": {"food": 4}}}]},
	{"id": "safe", "at": ["store"], "text": "계산대 밑에 잠긴 금고가 있어. 부수면 소리가 크게 날 거야.", "was": "계산대 밑에 잠긴 금고가 있었다.", "picks": [
		{"b": "부순다 · 오늘 밤 더 몰려온다", "way": "force", "win": {"say": "열었어! 주인이 석궁 볼트를 숨겨 뒀네. 소리가 꽤 컸어.", "more": {"bolts": 6, "parts": 1}, "noise": 1}},
		{"b": "그냥 둔다", "way": "flee", "win": {"say": "그래, 욕심내지 않을게."}},
		{"who": "minjun", "b": "소리 없이 연다", "way": "force", "win": {"say": "경첩을 들어 올려서 조용히 열었어. 아무도 못 들었을 거야.", "more": {"bolts": 6, "parts": 1}}}]},
	{"id": "kids", "at": ["store"], "not": "kids", "text": "남매 둘이 먹을 걸 찾고 있어. 며칠은 굶은 얼굴이야.", "was": "배고픈 남매를 만났다.", "picks": [
		{"b": "식량을 나눠 준다", "way": "help", "cost": {"food": 3}, "win": {"say": "나눠 줬어. 정비소 위치를 묻더라. 꼭 갚겠대.", "flag": "kids", "later": {"days": 2, "gives": {"parts": 3}, "say": "정문 앞에 꾸러미가 놓여 있다. “고마웠어요 — 편의점 남매”."}}},
		{"b": "우리도 모자란다", "way": "flee", "win": {"say": "…그냥 왔어. 발이 잘 안 떨어지네.", "tired": 0.1}},
		{"who": "seoyeon", "b": "다친 데도 치료해 준다", "way": "help", "cost": {"food": 3, "cloth": 1}, "win": {"say": "동생 팔이 곪고 있었어. 이제 괜찮을 거야. 꼭 갚겠대.", "flag": "kids", "later": {"days": 2, "gives": {"parts": 3, "wire": 1}, "say": "정문 앞에 꾸러미가 놓여 있다. “팔이 다 나았어요 — 편의점 남매”."}}}]},
	{"id": "cellar", "at": ["store"], "text": "지하 창고가 물에 잠겼어. 선반 위에는 아직 물건이 있어.", "was": "물에 잠긴 지하 창고가 있었다.", "picks": [
		{"b": "들어간다 · 지친다", "way": "force", "win": {"say": "꺼냈어! 온몸이 얼었어. 좀 쉬어야겠다.", "more": {"food": 4, "water": 3}, "tired": 0.25}},
		{"b": "위층만 뒤진다", "way": "flee", "win": {"say": "그래, 마른 데만 찾아볼게."}},
		{"who": "taeo", "b": "얕은 길을 찾는다", "way": "watch", "win": {"say": "벽을 따라가니 무릎까지만 잠기더라고. 다 챙겼어.", "more": {"food": 4, "water": 3}}}]},
	{"id": "mark", "at": ["store"], "once": true, "text": "벽에 빨간 글씨가 있어. “내일 다시 온다. 손대지 마라.” 약탈자들 같아.", "was": "벽에 약탈자가 남긴 글이 있었다.", "picks": [
		{"b": "먼저 다 챙긴다 · 한동안 빈다", "way": "force", "win": {"say": "싹 챙겼어. 그놈들, 화가 많이 나겠는데.", "mult": 1.5, "after": 2.0, "flag": "robbed"}},
		{"b": "숨어서 지켜본다 · 1시간 반", "way": "watch", "win": {"say": "그놈들이 하는 말을 들었어. 내일 어디에 물건이 많은지 알아냈어.", "back": 1.5, "later": {"days": 1, "news": true, "say": "약탈자들이 말하던 곳이 있다."}}},
		{"who": "harin", "b": "몰래 뒤쫓는다", "way": "watch", "win": {"say": "숨겨 둔 데를 찾았어! 들키지 않고 조금 들고 왔어.", "more": {"scrap": 5, "cloth": 2}}}]},

	# ------------------------------------------------------------ the hardware store
	{"id": "shelf", "at": ["hardware"], "text": "무너진 선반 밑에 부품 상자가 깔려 있어.", "was": "무너진 선반 밑에 부품 상자가 있었다.", "picks": [
		{"b": "꺼낸다 · 무너질 수 있다", "way": "force", "odds": 0.6, "win": {"say": "꺼냈어! 쓸 만한 부품이야.", "more": {"parts": 3}}, "lose": {"say": "무너졌어! {who} 다쳤어. 상자는 못 꺼냈어.", "hurt": 24}},
		{"b": "그냥 둔다", "way": "flee", "win": {"say": "알았어. 다른 데를 찾아볼게."}},
		{"who": "minjun", "b": "선반을 들어 올린다", "way": "force", "win": {"say": "내가 들고 있는 동안 빼냈어. 이 정도는 일도 아니지.", "more": {"parts": 3}}}]},
	{"id": "toolbox", "at": ["hardware"], "text": "잠긴 공구함이 있어. 흔들어 보니 뭐가 꽤 들었어.", "was": "잠긴 공구함이 있었다.", "picks": [
		{"b": "부순다 · 망가질 수 있다", "way": "force", "odds": 0.5, "win": {"say": "배선이 그대로 들어 있어!", "more": {"wire": 2}}, "lose": {"say": "안에 든 게 다 부서졌어. 고철로나 써야겠다.", "more": {"scrap": 3}}},
		{"b": "열쇠를 찾는다 · 1시간", "way": "watch", "win": {"say": "사무실에서 열쇠 꾸러미를 찾았어! 다른 데 맞는 열쇠도 있을 것 같아.", "more": {"wire": 2}, "back": 1.0, "flag": "keys"}}]},
	{"id": "aisle", "at": ["hardware"], "text": "감염체 셋이 통로를 막고 있어. 그 뒤가 창고야.", "was": "감염체 셋이 통로를 막고 있었다.", "picks": [
		{"b": "무기로 뚫는다 · 다친다", "way": "force", "win": {"say": "뚫었어. 좀 다쳤지만 창고까지 들어갔어.", "fight": true, "mult": 1.25}},
		{"b": "돌아간다 · 1시간 반", "way": "flee", "win": {"say": "알았어. 뒷길로 돌아갈게. 좀 늦어.", "back": 1.5}},
		{"who": "taeo", "b": "긴 창으로 막는다", "way": "force", "win": {"say": "좁은 데서는 창이 제일이지. 아무도 안 다쳤어.", "mult": 1.25}}]},
	{"id": "saw", "at": ["hardware"], "text": "전기톱이 아직 돌아가. 나무는 많은데 소리가 걱정이야.", "was": "아직 도는 전기톱이 있었다.", "picks": [
		{"b": "톱을 쓴다 · 쫓길 수 있다", "way": "force", "cost": {"fuel": 1}, "win": {"say": "잔뜩 켰어! 소리 듣고 온 놈들에게 {who} 좀 긁혔어.", "more": {"wood": 8}, "hurt": 15}},
		{"b": "손으로 켠다", "way": "flee", "win": {"say": "조용히 켤 수 있는 만큼만 켰어.", "more": {"wood": 3}}},
		{"who": "harin", "b": "톱을 켜 놓고 꾀어낸다", "way": "watch", "cost": {"fuel": 1}, "win": {"say": "톱 소리에 다 몰려가길래 내가 더 멀리 끌고 갔지. 그사이에 나무를 챙겼어.", "more": {"wood": 8}}}]},
	{"id": "owner", "at": ["hardware"], "once": true, "text": "가게 주인이 살아 있어! 다리를 절어. 창고를 혼자 지키고 있었대.", "was": "철물점 주인이 살아 있었다.", "picks": [
		{"b": "창고 일을 돕는다 · 2시간", "way": "help", "win": {"say": "창고를 막아 줬더니 철판을 줬어. 앞으로 언제든 오래.", "back": 2.0, "more": {"plate": 2}, "flag": "owner", "luck": 1.2}},
		{"b": "몰래 챙긴다 · 들킬 수 있다", "way": "force", "odds": 0.7, "win": {"say": "안 들켰어. 마음은 안 좋네.", "mult": 1.3, "flag": "thief"}, "lose": {"say": "들켰어! 산탄총을 쏘더라. {who} 스쳤어.", "hurt": 20, "mult": 1.3, "flag": "thief"}},
		{"who": "seoyeon", "b": "다친 다리를 봐 준다", "way": "help", "win": {"say": "부목을 대 줬어. 앞으로 언제든 오래. 철판도 줬어.", "more": {"plate": 2}, "flag": "owner", "luck": 1.2}}]},
	{"id": "owner2", "at": ["hardware"], "if": "owner", "pic": "owner", "text": "철물점 주인이 철판을 모아 뒀대. 고철 4개면 두 장 주겠대.", "was": "철물점 주인이 철판을 팔겠다고 했다.", "picks": [
		{"b": "바꾼다", "way": "help", "cost": {"scrap": 4}, "win": {"say": "바꿨어. 덤으로 차 얘기도 한참 하더라.", "more": {"plate": 2}}},
		{"b": "다음에 바꾼다", "way": "watch", "win": {"say": "알았어. 인사만 하고 갈게."}}]},

	# ------------------------------------------------------------ the clothing mall
	{"id": "dolls", "at": ["mall"], "text": "마네킹 사이에서 뭔가 움직였어. 가 볼까?", "was": "마네킹 사이에서 뭔가 움직였다.", "picks": [
		{"b": "다가간다 · 감염체일 수도 있다", "way": "force", "odds": 0.5, "win": {"say": "쥐였어. 그 뒤에 누가 숨겨 둔 배낭이 있네!", "more": {"cloth": 3, "food": 2}}, "lose": {"say": "감염체였어! {who} 물릴 뻔했어.", "hurt": 16}},
		{"b": "그쪽은 피한다", "way": "flee", "win": {"say": "그쪽은 안 갈게. 챙길 게 좀 줄겠다.", "mult": 0.8}},
		{"who": "harin", "b": "뒤로 돌아 들어간다", "way": "watch", "win": {"say": "뒤에서 보니 감염체가 벽에 끼어 있더라. 배낭만 쏙 빼 왔어.", "more": {"cloth": 3, "food": 2}}}]},
	{"id": "tent", "at": ["mall"], "text": "옥상에 천막이 여러 채 있어. 계단이 많이 삭았어.", "was": "옥상에 버려진 천막이 있었다.", "picks": [
		{"b": "올라간다 · 떨어질 수 있다", "way": "force", "odds": 0.7, "win": {"say": "천막을 다 걷어 왔어!", "more": {"cloth": 4, "rope": 2}}, "lose": {"say": "계단이 꺼졌어! {who} 떨어졌어. 천막은 챙겼어.", "more": {"cloth": 4, "rope": 2}, "hurt": 20}},
		{"b": "그냥 둔다", "way": "flee", "win": {"say": "그래, 아래층만 볼게."}},
		{"who": "taeo", "b": "썩은 데를 피해 오른다", "way": "watch", "win": {"say": "산에서는 늘 발밑부터 보거든. 다 걷어 왔어.", "more": {"cloth": 4, "rope": 2}}}]},
	{"id": "staff", "at": ["mall"], "text": "직원 창고가 잠겨 있어. 부수면 소리가 크게 날 거야.", "was": "직원 창고가 잠겨 있었다.", "picks": [
		{"b": "부순다 · 오늘 밤 더 몰려온다", "way": "force", "win": {"say": "옷감이 쌓여 있어! 문짝 떨어지는 소리가 좀 컸어.", "more": {"cloth": 5, "wire": 1}, "noise": 1}},
		{"b": "그냥 둔다", "way": "flee", "win": {"say": "알았어. 조용히 지나갈게."}},
		{"has": "keys", "b": "열쇠 꾸러미로 연다", "way": "watch", "win": {"say": "철물점 열쇠가 맞았어! 경비원이 입던 누빈 작업복이 걸려 있어.", "more": {"cloth": 3, "wire": 1}, "armor": 1, "drop": "keys"}}]},
	{"id": "boxes", "at": ["mall"], "text": "약 상자랑 옷감 상자가 있는데, 무거워서 하나만 들 수 있어.", "was": "무거운 상자가 둘 있었다.", "picks": [
		{"b": "약 상자 · 모두 기운을 차린다", "way": "help", "win": {"say": "약을 가져갈게. 다들 좀 나아질 거야.", "home": 30}},
		{"b": "옷감 상자", "way": "force", "win": {"say": "옷감을 가져갈게.", "more": {"cloth": 5}}},
		{"who": "seoyeon", "b": "필요한 약만 골라 둘 다", "way": "help", "win": {"say": "쓸 약만 주머니에 챙기니까 상자도 들 수 있어.", "home": 30, "more": {"cloth": 5}}}]},
	{"id": "voice", "at": ["mall"], "text": "안쪽에서 아이 목소리가 들려. “도와주세요.” 계속 같은 말만 해.", "was": "안쪽에서 도와 달라는 아이 목소리가 들렸다.", "picks": [
		{"b": "도우러 간다", "way": "help", "win": {"say": "함정이었어! 약탈자들이 녹음기를 틀어 놨어. {who} 맞고 볼트도 빼앗겼어.", "hurt": 25, "rob": {"bolts": 4}}},
		{"b": "지나친다", "way": "flee", "win": {"say": "…못 들은 걸로 할게. 자꾸 생각나네.", "tired": 0.1}},
		{"who": "taeo", "b": "가만히 들어 본다", "way": "watch", "win": {"say": "숨소리가 없어. 녹음이야. 함정을 뜯어서 들고 왔지.", "more": {"parts": 2, "rope": 2}}}]},

	# ------------------------------------------------------------ the petrol station
	{"id": "tank", "at": ["gas"], "text": "땅속 탱크에 연료가 남아 있어. 호스로 뽑으려면 오래 걸려.", "was": "땅속 탱크에 연료가 남아 있었다.", "picks": [
		{"b": "뽑는다 · 1시간", "way": "force", "win": {"say": "입안이 온통 기름 맛이야. 그래도 꽤 뽑았어.", "back": 1.0, "more": {"fuel": 3}}},
		{"b": "그냥 둔다", "way": "flee", "win": {"say": "알았어. 통에 든 것만 챙길게."}},
		{"who": "minjun", "b": "손 펌프를 돌린다", "way": "force", "win": {"say": "소방서에서 늘 하던 일이지. 금방 뽑았어.", "more": {"fuel": 4}}}]},
	{"id": "lorry", "at": ["gas"], "text": "멈춰 선 화물차가 있어. 운전석이 어두워서 안이 안 보여.", "was": "멈춰 선 화물차가 있었다.", "picks": [
		{"b": "운전석을 연다 · 다칠 수 있다", "way": "force", "odds": 0.55, "win": {"say": "비었어! 배선을 통째로 뜯어 왔어.", "more": {"wire": 3}}, "lose": {"say": "안에 있었어! {who} 다쳤어. 그래도 배선은 뜯었어.", "more": {"wire": 3}, "hurt": 20}},
		{"b": "바퀴를 뗀다 · 1시간 반", "way": "watch", "win": {"say": "바퀴 하나를 굴려서 가져갈게. 무겁다, 이거.", "more": {"tire": 1}, "back": 1.5}},
		{"who": "harin", "b": "뒷문으로 들어간다", "way": "watch", "win": {"say": "운전사가 알아채기 전에 배선만 빼서 뛰었어!", "more": {"wire": 3}}}]},
	{"id": "fire", "at": ["gas"], "text": "쓰레기통에 불이 붙었어! 주유기 바로 옆이야.", "was": "주유기 옆 쓰레기통에 불이 붙었다.", "picks": [
		{"b": "물을 부어 끈다", "way": "help", "cost": {"water": 2}, "win": {"say": "껐어! 옆에 있던 기름통도 무사해.", "more": {"fuel": 3}}},
		{"b": "물러난다 · 사흘 동안 덜 나온다", "way": "flee", "win": {"say": "터졌어! 다들 무사해. 한동안은 건질 게 별로 없겠다.", "until": {"burnt": 3}}},
		{"who": "minjun", "b": "흙으로 덮어 끈다", "way": "help", "win": {"say": "기름 불에는 물보다 흙이지. 기름통까지 챙겼어.", "more": {"fuel": 3}}}]},
	{"id": "horde", "at": ["gas"], "raid": true, "text": "길 건너로 감염체 무리가 지나가. 어디로 가는지 볼까?", "was": "길 건너로 감염체 무리가 지나갔다.", "picks": [
		{"b": "지켜본다 · 1시간", "way": "watch", "win": {"say": "그쪽으로 가고 있어.", "back": 1.0, "known": true}},
		{"b": "들키기 전에 피한다", "way": "flee", "win": {"say": "알았어. 조용히 빠져나갈게."}},
		{"who": "taeo", "b": "다른 길로 꾀어낸다", "way": "watch", "win": {"say": "돌을 던져서 몇 놈을 산 쪽으로 보냈어.", "calm": 2, "known": true}}]},
	{"id": "couple", "at": ["gas"], "once": true, "text": "차가 고장 난 부부를 만났어. 부인은 배가 많이 불렀어. 부품을 좀 달래.", "was": "차가 고장 난 부부를 만났다.", "picks": [
		{"b": "부품을 준다", "way": "help", "cost": {"parts": 2}, "win": {"say": "차가 살아났어! 우리가 모르는 길도 알려 줬어.", "road": true, "later": {"days": 1, "gives": {"fuel": 5}, "say": "주유소에서 만난 부부가 새벽에 기름통을 두고 갔다."}}},
		{"b": "그냥 간다", "way": "flee", "win": {"say": "…미안하다고 했어."}},
		{"who": "seoyeon", "b": "부인을 돌봐 준다", "way": "help", "cost": {"parts": 1}, "win": {"say": "아기는 건강해. 남편이 울더라. 길도 알려 줬어.", "road": true, "later": {"days": 1, "gives": {"fuel": 5}, "say": "주유소에서 만난 부부가 새벽에 기름통을 두고 갔다."}}}]},
	{"id": "kids2", "at": ["gas", "junk"], "if": "kids", "once": true, "pic": "kids", "text": "전에 도와준 남매를 다시 만났어. 약탈자가 물건을 숨긴 곳을 안대.", "was": "전에 도와준 남매를 다시 만났다.", "picks": [
		{"b": "그곳에 들른다 · 1시간 반", "way": "force", "win": {"say": "진짜였어! 깨끗한 엔진 부품이 있어. 남매한테 또 빚졌네.", "back": 1.5, "more": {"engine": 1, "wire": 1}, "flag": "robbed"}},
		{"b": "위험하다, 마음만 받는다", "way": "flee", "win": {"say": "고맙다고 하고 헤어졌어. 가진 걸 좀 나눠 주더라.", "more": {"food": 3}}}]},

	# ------------------------------------------------------------ the junkyard
	{"id": "dogs", "at": ["junk"], "not": "dogs", "text": "들개 무리가 으르렁대. 여기가 자기들 집인가 봐.", "was": "들개 무리가 길을 막았다.", "picks": [
		{"b": "먹을 것을 던져 준다", "way": "help", "cost": {"food": 2}, "win": {"say": "먹는 동안 지나갔어. 다들 무사해."}},
		{"b": "쫓아낸다 · 모두 다친다", "way": "force", "win": {"say": "쫓아냈어. 여기저기 물렸지만 안쪽까지 뒤졌어.", "hurt_all": 18, "mult": 1.2}},
		{"who": "taeo", "b": "길들인다", "way": "help", "win": {"say": "대장만 달래면 돼. 이제 우리가 오면 먼저 짖어서 알려 줄 거야.", "flag": "dogs"}}]},
	{"id": "crane", "at": ["junk"], "text": "크레인에 엔진이 매달려 있어. 멀쩡해 보여. 내려 볼까?", "was": "크레인에 엔진이 매달려 있었다.", "picks": [
		{"b": "내린다 · 떨어질 수 있다", "way": "force", "odds": 0.6, "win": {"say": "내렸어! 쓸 만한 엔진 부품이야.", "more": {"engine": 1}}, "lose": {"say": "떨어졌어! 부서진 조각만 주웠어. 소리가 온 동네에 울렸을 거야.", "more": {"parts": 2}, "noise": 1}},
		{"b": "그냥 둔다", "way": "flee", "win": {"say": "그래, 깔리면 큰일이지."}},
		{"who": "minjun", "b": "밧줄로 잡고 내린다", "way": "force", "odds": 0.9, "win": {"say": "천천히, 천천히… 됐어! 흠집 하나 없어.", "more": {"engine": 1}}, "lose": {"say": "밧줄이 끊어졌어! 조각만 주웠어.", "more": {"parts": 2}, "noise": 1}}]},
	{"id": "stuck", "at": ["junk"], "text": "찌그러진 차 안에 사람이 갇혀 있어. 아직 숨을 쉬어.", "was": "찌그러진 차 안에 사람이 갇혀 있었다.", "picks": [
		{"b": "구한다 · 1시간", "way": "help", "win": {"say": "꺼냈어! 갈 데가 있다며 부품을 주고 갔어.", "back": 1.0, "guest": 0.4, "more": {"parts": 2}}},
		{"b": "지나친다", "way": "flee", "win": {"say": "…눈이 마주쳤어. 그냥 가자.", "tired": 0.1}},
		{"who": "seoyeon", "b": "정신을 차리게 한다", "way": "help", "win": {"say": "깨어났어! 갈 데가 있다며 부품을 주고 갔어.", "back": 1.0, "guest": 0.7, "more": {"parts": 2}}}]},
	{"id": "press", "at": ["junk"], "text": "자동차 압축기가 아직 돌아가. 철판을 뽑을 수 있겠는데 엄청 시끄러울 거야.", "was": "아직 도는 압축기가 있었다.", "picks": [
		{"b": "돌린다 · 오늘 밤 더 몰려온다", "way": "force", "cost": {"fuel": 2}, "win": {"say": "철판 세 장! 귀가 먹먹해. 온 도시가 들었을 거야.", "more": {"plate": 3}, "noise": 2}},
		{"b": "손으로 뜯는다", "way": "flee", "win": {"say": "조용히 뜯을 수 있는 만큼만 챙겼어.", "more": {"scrap": 4}}}]},
	{"id": "boss", "at": ["junk"], "not": "spared", "once": true, "text": "약탈자들이 길을 막았어. 두목이 통행료를 내래.", "was": "약탈자들이 길을 막고 통행료를 달라고 했다.", "picks": [
		{"b": "고철을 준다", "way": "help", "cost": {"scrap": 6}, "win": {"say": "셈은 정확하네. 이제 안 막겠대."}},
		{"b": "싸운다 · 여럿일수록 유리하다", "way": "force", "odds": "fight", "win": {"say": "이겼어! 두목이 짐을 버리고 달아났어.", "more": {"parts": 4, "fuel": 2}, "hurt": 12}, "lose": {"say": "졌어… 짐을 반이나 빼앗겼어. {who} 많이 다쳤어.", "hurt": 30, "mult": 0.5}},
		{"who": "harin", "b": "따돌린다", "way": "flee", "win": {"say": "차 사이로 뛰니까 못 쫓아오더라. 흘린 게 좀 있어.", "mult": 0.8}}]},
	{"id": "boss_kind", "at": ["junk"], "if": "spared", "once": true, "pic": "boss", "text": "약탈자들이 길을 막았는데… 전에 우리가 살려 준 사람이 두목 옆에 있어.", "was": "약탈자들 사이에 우리가 살려 준 사람이 있었다.", "picks": [
		{"b": "인사한다", "way": "help", "win": {"say": "그냥 보내 줬어. 철판까지 실어 주더라. 살려 두길 잘했다.", "more": {"plate": 1, "fuel": 2}}},
		{"b": "조용히 지나간다", "way": "flee", "win": {"say": "고개만 끄덕이고 지나갔어. 아무도 안 막더라."}}]},

	# ------------------------------------------------------------ anywhere
	{"id": "door", "at": [], "text": "안쪽 문이 잠겨 있어. 부수면 소리가 꽤 날 텐데, 안에 뭐가 많아 보여.", "was": "안쪽에 잠긴 문이 있었다.", "picks": [
		{"b": "부수고 들어간다 · 다칠 수 있다", "way": "force", "odds": 0.55, "win": {"say": "열었어! 아무도 안 왔어. 많이 챙겨 간다.", "mult": 1.4}, "lose": {"say": "열었어. 소리 듣고 몇 놈이 왔는데, {who} 좀 긁혔어. 그래도 많이 챙겼어.", "mult": 1.4, "hurt": 16}},
		{"b": "그냥 두고 온다", "way": "flee", "win": {"say": "그래, 욕심내지 않을게."}}]},
	{"id": "block", "at": ["store", "mall", "gas", "junk"], "text": "감염체 셋이 길을 막고 있어. 뚫을까, 돌아갈까?", "was": "감염체 셋이 길을 막고 있었다.", "picks": [
		{"b": "무기로 뚫는다 · 다친다", "way": "force", "win": {"say": "뚫었어. 좀 다쳤지만 괜찮아.", "fight": true, "mult": 1.25}},
		{"b": "돌아간다 · 1시간 반", "way": "flee", "win": {"say": "알았어. 돌아서 갈게. 좀 늦을 거야.", "back": 1.5}},
		{"who": "harin", "b": "끌고 뛴다", "way": "flee", "win": {"say": "한 바퀴 뛰고 왔어. 길이 텅 비었지!", "mult": 1.25, "tired": 0.1}}]},
	{"id": "more", "at": [], "text": "생각보다 많이 남아 있어. 무겁지만 더 들 수는 있어.", "was": "생각보다 많이 남아 있었다.", "picks": [
		{"b": "들 수 있는 만큼 든다 · 지친다", "way": "force", "win": {"say": "좋아, 다 짊어졌어. 내일은 좀 쉬어야겠다.", "mult": 1.4, "tired": 0.25}},
		{"b": "무리하지 않는다", "way": "watch", "win": {"say": "그래, 욕심내지 않을게."}}]},
	{"id": "trade", "at": [], "text": "떠돌이를 만났어. 먹을 걸 줄 테니 고철을 달래.", "was": "떠돌이가 고철을 먹을 것과 바꾸자고 했다.", "picks": [
		{"b": "식량 4개와 바꾼다", "way": "help", "cost": {"scrap": 3}, "win": {"say": "바꿨어. 통조림이 네 개야.", "more": {"food": 4}}},
		{"b": "그냥 보낸다", "way": "watch", "win": {"say": "알았어. 그냥 보낼게."}}]},
	{"id": "roof", "at": ["mall", "gas", "junk"], "text": "지붕이 내려앉은 안쪽에 부품 상자가 보여. 좀 위험해 보여.", "was": "무너진 지붕 아래에 부품 상자가 보였다.", "picks": [
		{"b": "꺼내 온다 · 무너질 수 있다", "way": "force", "odds": 0.6, "win": {"say": "꺼냈어! 쓸 만한 부품이야.", "more": {"parts": 3}}, "lose": {"say": "무너졌어! {who} 다쳤어. 부품은 못 꺼냈어.", "hurt": 24}},
		{"b": "위험하다, 두고 온다", "way": "flee", "win": {"say": "그래, 목숨이 먼저지."}},
		{"who": "minjun", "b": "기둥을 받치고 들어간다", "way": "force", "win": {"say": "받쳐 놓으면 안 무너져. 부품 꺼냈어.", "more": {"parts": 3}}}]},
	{"id": "herd", "at": ["store", "hardware", "mall", "junk"], "raid": true, "text": "길 건너에 감염체 무리가 있어. 어디로 가는지 지켜볼까?", "was": "길 건너에서 감염체 무리를 봤다.", "picks": [
		{"b": "지켜본다 · 1시간", "way": "watch", "win": {"say": "그쪽으로 가고 있어.", "back": 1.0, "known": true}},
		{"b": "들키기 전에 피한다", "way": "flee", "win": {"say": "알았어. 조용히 빠져나갈게."}}]},

	# ------------------------------------------------------------ their own stories, once a game
	{"id": "locker", "story": "seoyeon", "at": [], "room": 2.0, "text": "내가 일하던 병원이 이 근처야. 사물함에 약이 남아 있을 거야.", "was": "서연이 일하던 병원이 근처에 있었다.", "picks": [
		{"b": "들러 온다 · 2시간", "way": "help", "win": {"say": "찾았어. 동료가 쓴 쪽지도 같이. 이제 더 빨리 낫게 할 수 있어.", "back": 2.0, "flag": "pills", "fact": "치료 침대에서 두 배 빨리 낫는다"}},
		{"b": "다음에 간다", "way": "flee", "win": {"say": "…그래. 지금은 그럴 때가 아니지.", "tired_who": ["seoyeon", 0.15]}}]},
	{"id": "fallen", "story": "seoyeon", "at": [], "text": "약탈자 한 명이 쓰러져 있어. 피를 많이 흘렸지만 아직 살릴 수 있어.", "was": "쓰러진 약탈자를 만났다.", "picks": [
		{"b": "살린다", "way": "help", "cost": {"cloth": 2, "water": 2}, "win": {"say": "살렸어. 이름도 안 묻더라. 빚은 갚겠대.", "flag": "spared", "skip": true}},
		{"b": "두고 간다 · 볼트를 챙긴다", "way": "force", "win": {"say": "…볼트만 챙겨 갈게. 살릴 수 있었는데.", "more": {"bolts": 8}, "tired_who": ["seoyeon", 0.1]}}]},
	{"id": "knee", "story": "harin", "at": [], "text": "있잖아… 무릎이 아파. 전부터 그랬는데 말을 못 했어.", "was": "하린의 무릎이 오래 아팠던 것을 알았다.", "picks": [
		{"b": "이틀 쉬게 한다", "way": "help", "win": {"say": "고마워. 좀 쉴게. 다 나으면 훨씬 빨리 뛸 거야!", "rest": ["harin", 2], "flag": "swift", "fact": "이틀 뒤부터 하린이 낀 원정이 1시간 짧아진다"}},
		{"b": "조금만 참게 한다", "way": "force", "win": {"say": "괜찮아, 참을 만해. …아마도.", "flag": "knee", "fact": "다음 원정에서 크게 다칠 수 있다"}}]},
	{"id": "chase", "story": "harin", "at": [], "text": "무리가 쫓아와! 내가 혼자 꾀어낼 테니까 그동안 물건을 챙기면 돼.", "was": "쫓아오는 무리를 하린이 혼자 꾀어내겠다고 했다.", "picks": [
		{"b": "하린을 믿는다 · 크게 다칠 수 있다", "way": "force", "odds": 0.75, "win": {"say": "봤지? 아무도 나 못 잡아! 짐은 다 챙겼지?", "mult": 1.5}, "lose": {"say": "넘어졌어… 겨우 빠져나왔어. 좀 많이 아파.", "mult": 1.5, "hurt_who": ["harin", 45]}},
		{"b": "같이 달아난다", "way": "flee", "win": {"say": "짐을 반은 버렸어. 그래도 다 같이 왔어.", "mult": 0.5}}]},
	{"id": "burning", "story": "minjun", "at": [], "text": "집이 불타고 있는데 안에서 사람 소리가 나. 나 들어갈게. 괜찮지?", "was": "불타는 집에서 사람 소리가 났다.", "picks": [
		{"b": "들여보낸다 · 민준이 다친다", "way": "help", "win": {"say": "데리고 나왔어! 갈 데가 있다며 기름통을 주고 갔어.", "hurt_who": ["minjun", 20], "guest": 0.6, "more": {"fuel": 4}}},
		{"b": "막는다", "way": "flee", "win": {"say": "…소리가 멈췄어. 구할 수 있었는데.", "tired_who": ["minjun", 0.2]}}]},
	{"id": "axe", "story": "minjun", "at": [], "room": 2.0, "text": "내가 일하던 소방서가 가까워. 그때 쓰던 도끼가 있을 거야.", "was": "민준이 일하던 소방서가 근처에 있었다.", "picks": [
		{"b": "들러 온다 · 2시간", "way": "help", "win": {"say": "그대로 있었어. 손에 딱 맞네. 이제 좀 든든하다.", "back": 2.0, "flag": "axe", "fact": "민준의 공격이 25% 강해진다"}},
		{"b": "그냥 온다", "way": "flee", "win": {"say": "그래. 도끼는 도끼일 뿐이지."}}]},
	{"id": "cabin", "story": "taeo", "at": [], "room": 3.0, "text": "내가 지내던 오두막이 산 중턱에 있어. 말린 고기가 남았을 거야.", "was": "태오가 지내던 오두막이 근처에 있었다.", "picks": [
		{"b": "들러 온다 · 3시간", "way": "help", "win": {"say": "쥐가 좀 먹었지만 아직 많아. 모피도 몇 장 챙겼어.", "back": 3.0, "more": {"food": 10, "cloth": 4}}},
		{"b": "그냥 온다", "way": "flee", "win": {"say": "그래. 겨울 전에 한번 가면 되지."}}]},
	{"id": "tracks", "story": "taeo", "at": [], "room": 2.0, "text": "큰 무리의 흔적을 찾았어. 따라가 보면 언제 오는지 알 수 있어.", "was": "태오가 큰 무리의 흔적을 찾았다.", "picks": [
		{"b": "따라간다 · 2시간", "way": "watch", "win": {"say": "발자국을 읽었어.", "back": 2.0, "tell": 3}},
		{"b": "그만둔다", "way": "flee", "win": {"say": "알았어. 깊이 들어가진 않을게."}}]},
]


static func get_event(id: String) -> Dictionary:
	for e in ALL:
		if e["id"] == id:
			return e
	return {}


static func picture(ev: Dictionary) -> String:
	return "res://art/events/ev_%s.png" % String(ev.get("pic", ev.get("id", "")))
