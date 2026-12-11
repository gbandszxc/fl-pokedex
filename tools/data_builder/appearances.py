"""同一 variety 的可见外观。只保存展示差异，不复制种族值、学习集或进化节点。"""

from collections.abc import Callable

# 绅士蛾保留进化前蓑衣，粉蝶虫/粉蝶蛹记录未来的花纹，自身不改变外观。
HIDDEN_VARIETIES = {414, 664, 665}
# 性别已拆为独立 variety，分别有自己的数据和图片。
GENDER_VARIETIES = {678, 876, 902, 916}

# 短提示是图鉴的辨认说明，独立于游戏版本原文。
NOTES = {
    "cherrim-overcast": "阳光减弱时，花瓣合拢。",
    "cherrim-sunshine": "阳光强烈时，花瓣展开。",
    "xerneas-neutral": "放松时，鹿角呈浅蓝色。",
    "xerneas-active": "进入对战时，鹿角亮起彩光。",
    "sinistea-phony": "杯底没有真品印记。",
    "sinistea-antique": "杯底有真品印记，正面看不见。",
    "polteageist-phony": "壶底没有真品印记。",
    "polteageist-antique": "壶底有真品印记，正面看不见。",
    "poltchageist-counterfeit": "茶罐上没有落款。",
    "poltchageist-artisan": "茶罐上有落款。",
    "sinistcha-unremarkable": "茶碗上没有落款。",
    "sinistcha-masterpiece": "茶碗上有落款。",
}
GROUP_NOTES = {
    412: "用身边的材料制作蓑衣。",
    422: "栖息的海域不同，颜色和外形也不同。",
    423: "栖息的海域不同，颜色和外形也不同。",
    493: "携带不同石板时，属性随之改变。",
    585: "毛色随季节改变。",
    586: "角上的植物随季节改变。",
    649: "卡带改变「高科技光炮」的属性。",
    666: "翅膀的花纹与诞生地有关。",
    676: "修剪体毛可以改变造型。",
    773: "携带不同存储碟时，属性随之改变。",
    869: "口味和糖饰共同决定外观。",
}


def build_appearances(read: Callable[[str], list[dict]], groups: dict[int, list[dict]],
                      zh: dict[int, str], en: dict[int, str]) -> list[tuple]:
    overrides = {}
    for row in read("pokemon_form_types.csv"):
        # 锁定版本中仅阿尔宙斯和银伴战兽有单属性覆盖。
        assert row["slot"] == "1", "出现多属性外观，请扩展外观属性映射"
        overrides[int(row["pokemon_form_id"])] = int(row["type_id"])
    type_names = {int(r["type_id"]): r["name"] for r in read("type_names.csv")
                  if r["local_language_id"] == "12"}
    item_names = {r["item_id"]: r["name"] for r in read("item_names.csv")
                  if r["local_language_id"] == "12"}
    sweets = {r["identifier"]: item_names[r["id"]] for r in read("items.csv")
              if r["identifier"].endswith("-sweet") and r["id"] in item_names}
    creams = {r["form_identifier"].removesuffix("-strawberry-sweet"): zh[int(r["id"])]
              for r in groups[869] if r["form_identifier"].endswith("-strawberry-sweet")}

    rows = []
    for vid, forms in sorted(groups.items()):
        if len(forms) < 2 or vid in HIDDEN_VARIETIES:
            continue
        for form in forms:
            key = form["form_identifier"] or "normal"
            if form["identifier"] == "arceus-unknown":  # 第四世代未使用的 ??? 属性
                continue
            fid = int(form["id"])
            is_default = int(form["is_default"])
            name = zh.get(fid)
            english = en.get(fid) or "Normal"
            if vid == 172:
                name = "普通" if is_default else "刺刺耳皮丘"
            elif vid == 201:
                name = english  # A–Z、!、?
                # 201.png 实际为 F，A 取 HOME 同名图。
                is_default = int(key == "f")
            elif vid == 493:
                name = type_names[overrides.get(fid, 1)] + "属性"
            elif vid == 649 and is_default:
                name, english = "无卡带", "No Drive"
            elif vid == 869:
                cream, sweet_kind, _ = key.rsplit("-", 2)
                sweet = f"{sweet_kind}-sweet"
                name = f"{creams[cream]} · {sweets[sweet]}"
            assert name, f"外观缺少名称：{form['identifier']}"
            # 来悲茶/怖思壶两张正面图完全相同，复用原图并说明底部印记。
            stem = str(vid) if is_default or vid in (854, 855) else f"{vid}-{key}"
            rows.append((vid, key, name, english, is_default, int(form["form_order"]),
                         f"assets/pokemon/full/{stem}.webp", overrides.get(fid),
                         NOTES.get(form["identifier"], GROUP_NOTES.get(vid))))

    # HOME 雌雄图成对展示，避免把风格或姿势不同的原画当作雄性。
    gender_ids = {int(r["id"]) for r in read("pokemon_species.csv")
                  if r["has_gender_differences"] == "1"}
    gender_ids.add(10235)  # 洗翠狃拉亦有性别差异
    for vid in sorted(gender_ids - GENDER_VARIETIES):
        if len(groups[vid]) > 1:  # 轻飘飘、胖嘟嘟、火炎狮已有官方外观行
            continue
        rows.append((vid, "artwork", "原画", "Artwork", 1, 0,
                     f"assets/pokemon/full/{vid}.webp", None, None))
        for order, (key, name) in enumerate((("male", "雄性"), ("female", "雌性")), 1):
            note = "背面可见尾部斑点的差异。" if vid == 255 else None
            rows.append((vid, key, name, key.title(), 0, order,
                         f"assets/pokemon/full/{vid}-{key}.webp", None, note))
    return rows


def sprite_source(stem: str) -> str:
    """返回锁定 sprites 仓库中相对于 sprites/pokemon 的 PNG 路径（无后缀）。"""
    number, _, key = stem.partition("-")
    if stem == "201-a":
        return f"other/home/{stem}"
    if key in ("male", "female") and number not in ("592", "593", "668"):
        # 火稚鸡正面两张完全相同，性别差异只在背面可见。
        folder = "back" if number == "255" else "other/home"
        if key == "female":
            folder += "/female"
        return f"{folder}/{number}"
    return f"other/official-artwork/{stem}"
