#!/usr/bin/env python3
"""Gera o conteúdo do app nativo a partir dos arquivos do projeto Flutter.

Uso: python3 ios-native/Scripts/build_content.py

O banco original mistura dois formatos de pergunta. Este script unifica os dois,
remove repetidas, corrige erros conhecidos e extrai a referência bíblica citada
na explicação quando a pergunta não traz uma.
"""
import copy
import json
import re
import unicodedata
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = ROOT / "ios-native/QuizCore/Sources/QuizCore/Resources"

# id -> campos corrigidos (perguntas cuja resposta não estava entre as opções).
FIXES = {
    177: {"options": ["Amós", "Oseias", "Joel", "Malaquias"], "correctAnswer": "Oseias"},
    186: {"correctAnswer": "Uma"},
}

EXTRA_ALIASES = {
    "salmo": "sl", "cantares": "ct", "canticodoscanticos": "ct", "lamentacoes": "lm",
    "filemon": "fm",
}


def fold(text):
    text = unicodedata.normalize("NFD", text.lower())
    return re.sub(r"[^a-z0-9]", "", text)


def load(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def fix_text(text):
    # Aspas retas viram tipográficas; apóstrofos dentro de palavras (go'el) ficam como estão.
    text = re.sub(r"(?<!\w)'(.+?)'(?!\w)", r"“\1”", text)
    return text.strip()


def replace(item, old, new):
    """Troca um trecho na pergunta, nas opções e na explicação; falha se ele não existir."""
    assert old in " ".join([item["text"], *item["options"], item["explanation"]]), (item["id"], old)
    item["text"] = item["text"].replace(old, new)
    item["options"] = [o.replace(old, new) for o in item["options"]]
    item["explanation"] = item["explanation"].replace(old, new)


def whole_word(word):
    return re.compile(rf"(?<![\w-]){re.escape(word)}(?![\w-])")


def correct_questions(questions):
    """Aplica corrections.json e, de to_approve.json, só o que tiver "approved": true."""
    original = copy.deepcopy(questions)
    by_id = {q["id"]: q for q in questions}
    corrections = load(HERE / "corrections.json")
    for id, old, new in corrections["text"]:
        replace(by_id[id], old, new)
    for old, new in corrections["names"].items():
        word = whole_word(old)
        for q in questions:
            q["text"] = word.sub(new, q["text"])
            q["options"] = [word.sub(new, o) for o in q["options"]]
            q["explanation"] = word.sub(new, q["explanation"])
    write_review(original, copy.deepcopy(questions))
    removed = set()
    for change in load(HERE / "to_approve.json"):
        if not change.get("approved"):
            continue
        for old, new in change.get("edits", []):
            replace(by_id[change["id"]], old, new)
        by_id[change["id"]].update(change.get("set", {}))
        if change.get("remove"):
            removed.add(change["id"])
    return [q for q in questions if q["id"] not in removed]


def write_group(lines, changes, by_id, heading, intro):
    if not changes:
        return
    lines += [f"## {heading} ({len(changes)})", "", intro, ""]
    for group, title in [("resposta", "Resposta errada ou confusa"), ("duas certas", "Mais de uma opção certa"),
                         ("retirar", "Retirar"), ("sentido", "Informação errada ou pergunta sem sentido")]:
        items = [c for c in changes if c["group"] == group]
        if not items:
            continue
        lines += [f"### {title} ({len(items)})", ""]
        for c in items:
            q = by_id[c["id"]]
            lines += [f'**{c["id"]}. {q["text"]}**', "", f'- Resposta antes: {q["options"][q["answer"]]}',
                      f'- Problema: {c["problem"]}']
            lines += [f"- Trocar “{old}” por “{new}”" if new else f"- Tirar “{old.strip()}”" for old, new in c.get("edits", [])]
            new = c.get("set", {})
            if "text" in new:
                lines.append(f'- Nova pergunta: {new["text"]}')
            if "options" in new or "answer" in new:
                options, answer = new.get("options", q["options"]), new.get("answer", q["answer"])
                lines.append("- Novas opções: " + " / ".join(f"**{o}** (certa)" if i == answer else o for i, o in enumerate(options)))
            if "explanation" in new:
                lines.append(f'- Nova explicação: {new["explanation"]}')
            lines.append("")


def write_review(before, corrected):
    """Lista cada mudança, com antes e depois, para conferência humana."""
    corrections, pending = load(HERE / "corrections.json"), load(HERE / "to_approve.json")
    cell = lambda text: text.replace("|", "\\|").strip() or "(retirado)"
    by_id = {q["id"]: q for q in corrected}
    lines = ["# Revisão das perguntas", "",
             "Arquivo gerado por `Scripts/build_content.py`. O `assets/questions.json` original não é alterado.", ""]
    write_group(lines, [c for c in pending if not c.get("approved")], by_id, "Aguardando aprovação",
                'Mudam a resposta ou o sentido e **ainda não estão no app**. Para aprovar, ponha `"approved": true` '
                "no item em `Scripts/to_approve.json` e rode o script de novo.")
    write_group(lines, [c for c in pending if c.get("approved")], by_id, "Aprovado: mudanças de resposta ou sentido",
                "Já estão no app. A pergunta em negrito é a versão antiga.")
    lines += [f'## Já corrigido: digitação e frases quebradas ({len(corrections["text"])})', "",
              "| Pergunta | Antes | Depois |", "|---|---|---|"]
    lines += [f"| {id} | {cell(old)} | {cell(new)} |" for id, old, new in corrections["text"]]
    lines += ["", "## Já corrigido: nomes com mais de uma grafia", "", "| Antes | Depois | Perguntas |", "|---|---|---|"]
    for old, new in corrections["names"].items():
        word = whole_word(old)
        ids = [str(q["id"]) for q in before if word.search(" ".join([q["text"], *q["options"], q["explanation"]]))]
        lines.append(f'| {old} | {new} | {", ".join(ids)} |')
    lines += ["", "## Já corrigido: texto da Bíblia", "",
              "Além destes, letras trocadas em série (“nào”, “capitàes”) e “TodoPoderoso” foram consertadas, e Babilônia, Macedônia, Betânia, Tessalônica e Áqüila ganharam maiúscula onde faltava.", "",
              "| Versículo | Antes | Depois |", "|---|---|---|"]
    lines += [f"| {b} {c}:{v} | {cell(re.sub(chr(91) + chr(0x80) + '-' + chr(0x9f) + chr(93), '□', old))} | {cell(new)} |"
              for b, c, v, old, new in corrections["bible"]]
    (HERE.parent / "REVISAO-PERGUNTAS.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


# O arquivo escreve estes nomes ora com maiúscula, ora sem.
LOWERCASE_NAMES = re.compile(r"\b(babilônia|macedônia|betânia|tessalônica|áqüila)\b")


def correct_bible(bible):
    """Conserta letras trocadas e trechos cortados no arquivo da Bíblia."""
    books = {b["name"]: b["chapters"] for b in bible}
    for name, chapter, verse, old, new in load(HERE / "corrections.json")["bible"]:
        verses = books[name][chapter - 1]
        assert old in verses[verse - 1], (name, chapter, verse, old)
        verses[verse - 1] = verses[verse - 1].replace(old, new)
    for chapters in books.values():
        for verses in chapters:
            # "nào", "capitàes" -> "não", "capitães"
            verses[:] = [re.sub(r"(?<=[a-z])à(?=[oe])", "ã", v).replace("TodoPoderoso", "Todo-Poderoso")
                         for v in verses]
            verses[:] = [LOWERCASE_NAMES.sub(lambda m: m[0].capitalize(), v) for v in verses]


def main():
    bible = load(ROOT / "assets/data/bible_acf.json")
    correct_bible(bible)
    books = {b["abbrev"]: b for b in bible}
    for book in bible:
        book["chapters"] = [[re.sub(r"\s+", " ", v).strip() for v in c] for c in book["chapters"]]
    aliases = {fold(b["name"]): b["abbrev"] for b in bible} | EXTRA_ALIASES
    aliases["jo"] = "jó"

    names = [b["name"] for b in bible] + ["Salmo", "Cantares", "Filemon", "Lamentações", "Oseias"]
    names = "|".join(sorted(map(re.escape, names), key=len, reverse=True))
    pattern = re.compile(rf"(?<!\w)({names})\s(\d+)(?:\s*:\s*(\d+)(?:\s*[-–]\s*(\d+))?)?(?!\d)")

    def find_reference(text):
        """Primeira citação válida; prefere as que trazem versículo."""
        chapter_only = None
        for match in pattern.finditer(text or ""):
            book = books.get(aliases.get(fold(match[1]), ""))
            chapter = int(match[2])
            if not book or not 1 <= chapter <= len(book["chapters"]):
                continue
            title = f'{book["name"]} {chapter}'
            if match[3] is None:
                chapter_only = chapter_only or title
                continue
            count = len(book["chapters"][chapter - 1])
            first, last = int(match[3]), int(match[4] or match[3])
            if not 1 <= first <= count:
                continue
            last = min(last, count)
            return f"{title}:{first}" + (f"-{last}" if last > first else "")
        return chapter_only

    questions, seen = [], set()
    for position, raw in enumerate(load(ROOT / "assets/questions.json"), start=1):
        raw = raw | FIXES.get(raw.get("id"), {})
        text = fix_text(raw.get("text") or raw["question"])
        if fold(text) in seen:
            continue
        seen.add(fold(text))
        options = [fix_text(o) for o in raw["options"]]
        answer = options.index(fix_text(raw["correctAnswer"])) if "correctAnswer" in raw else raw["correctIndex"]
        assert len(set(options)) == 4 and 0 <= answer < 4, text
        item = {
            "id": raw.get("id", position), "text": text, "options": options, "answer": answer,
            "category": raw["category"], "difficulty": raw["difficulty"],
            "explanation": fix_text(raw["explanation"]),
        }
        reference = find_reference(raw.get("reference")) or find_reference(raw["explanation"])
        if reference:
            item["reference"] = reference
        if re.match(r"(todas as alternativas|ambas as)", options[3], re.I):
            item["keepsLastOption"] = True
        questions.append(item)

    questions = correct_questions(questions)
    assert all(len(set(q["options"])) == 4 and 0 <= q["answer"] < 4 for q in questions)
    assert len({q["id"] for q in questions}) == len(questions)
    for new in load(HERE / "new_questions.json"):
        if new.pop("approved"):
            assert find_reference(new["reference"]) == new["reference"], new["reference"]
            questions.append(new)
    assert len({fold(q["text"]) for q in questions}) == len(questions)
    by_id = {q["id"]: q for q in questions}
    assert len(by_id) == len(questions)
    for group in load(HERE / "same_question.json"):
        for id in group:
            assert "group" not in by_id[id], f"{id} está em dois grupos"
            by_id[id]["group"] = group[0]
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "questions.json").write_text(json.dumps(questions, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    (OUT / "bible.json").write_text(json.dumps(bible, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    without = [q for q in questions if "reference" not in q]
    distinct = len({q.get("group", q["id"]) for q in questions})
    print(f"{len(questions)} perguntas ({distinct} assuntos distintos), {len(without)} sem referência, {len(bible)} livros")


if __name__ == "__main__":
    main()
