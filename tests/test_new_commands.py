#!/usr/bin/python3 -I
"""Команды, которых нет у bash-эталона (сверять не с чем): wall-delete, launcher-open, Wallpaper FX выкл.

  /usr/bin/python3 -I tests/test_new_commands.py

Песочница: свой HOME в свежем каталоге под $XDG_RUNTIME_DIR, gio / omarchy-* / setsid — заглушки,
пишущие вызовы в лог (gio trash переносит файл в *.trashed). Живой стол не трогается."""
import json
import os
import subprocess
import sys
import tempfile

PLUGIN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RUN = os.path.join(PLUGIN, "backend/run.py")


def sandbox():
    base = tempfile.mkdtemp(prefix="customizer-new.", dir=os.environ.get("XDG_RUNTIME_DIR") or None)
    home, stubs, log = (os.path.join(base, n) for n in ("home", "stubs", "calls.log"))
    os.makedirs(stubs)
    for name in ("gio", "omarchy-theme-bg-next", "notify-send", "setsid", "omarchy",
                 "omarchy-launch-floating-terminal-with-presentation"):
        extra = '[ "$1" = trash ] && mv "$2" "$2.trashed"\n' if name == "gio" else ""
        with open(os.path.join(stubs, name), "w") as f:
            f.write(f'#!/bin/sh\nprintf "%s\\n" "{name} $*" >> "{log}"\n{extra}')
        os.chmod(os.path.join(stubs, name), 0o755)
    env = dict(os.environ, HOME=home, PATH=stubs + ":" + os.environ["PATH"])
    env.pop("XDG_CONFIG_HOME", None)
    return base, home, log, env


def run(env, *args):
    r = subprocess.run(["/usr/bin/python3", "-I", RUN, *args], env=env, capture_output=True, text=True)
    return r.returncode, r.stdout.strip()


def calls(log):
    try:
        return open(log).read().splitlines()
    except FileNotFoundError:
        return []


def main():
    base, home, log, env = sandbox()
    fails = []

    def check(name, cond):
        print(("ok    " if cond else "FAIL  ") + name)
        if not cond:
            fails.append(name)

    # ── wall-delete ──
    own_dir = os.path.join(home, ".config/omarchy/backgrounds/demo/sub")
    theme_dir = os.path.join(home, ".config/omarchy/themes/demo/backgrounds")
    stock_dir = os.path.join(home, ".local/state/omarchy/current/theme/backgrounds")
    for d in (own_dir, theme_dir, stock_dir):
        os.makedirs(d)
    f = {"own": os.path.join(own_dir, "own.png"), "theme": os.path.join(theme_dir, "theme.jpg"),
         "stock": os.path.join(stock_dir, "stock.png"), "cur": os.path.join(own_dir, "cur.webp"),
         "txt": os.path.join(own_dir, "notes.txt")}
    for p in f.values():
        open(p, "wb").write(b"x")
    os.symlink(f["cur"], os.path.join(home, ".local/state/omarchy/current/background"))
    fav = os.path.join(home, ".config/omarchy/customizer/favorite-wallpapers.json")
    os.makedirs(os.path.dirname(fav))
    json.dump([f["own"], f["stock"]], open(fav, "w"))

    check("own wallpaper → trash", run(env, "wall-delete", f["own"])[0] == 0 and os.path.exists(f["own"] + ".trashed"))
    check("favorite removed", json.load(open(fav)) == [f["stock"]])
    check("theme wallpaper → trash", run(env, "wall-delete", f["theme"])[0] == 0 and not os.path.exists(f["theme"]))
    check("stock copy refused", run(env, "wall-delete", f["stock"])[0] == 1 and os.path.exists(f["stock"]))
    check("non-image refused", run(env, "wall-delete", f["txt"])[0] == 1 and os.path.exists(f["txt"]))
    check("missing file refused", run(env, "wall-delete", f["own"])[0] == 1)
    n = len(calls(log))
    check("current wallpaper: next first, then trash",
          run(env, "wall-delete", f["cur"])[0] == 0 and calls(log)[n:] == ["omarchy-theme-bg-next ", f"gio trash {f['cur']}"])

    # ── launcher-open ──
    def last_payload():
        line = calls(log)[-1]
        prefix = "setsid -f omarchy-shell shell summon omarchy.menu "
        return json.loads(line[len(prefix):]) if line.startswith(prefix) else None

    run(env, "launcher-open")
    check("launcher-open: root, no return", last_payload() == {"menu": "root"})
    run(env, "launcher-open", "aurora", "skin:aurora")
    p = last_payload() or {}
    check("launcher-open skin + return to row",
          p.get("skin") == "aurora" and json.loads(p.get("returnTo", "{}")) == {"category": "launcher", "value": "skin:aurora"})
    run(env, "launcher-open", "", "home")
    p = last_payload() or {}
    check("launcher-open from home returns to {}", "skin" not in p and json.loads(p.get("returnTo", "null")) == {})
    run(env, "apply", "launcher", "open")
    p = last_payload() or {}
    check("apply launcher open returns to its row", json.loads(p.get("returnTo", "{}")).get("value") == "open")

    # ── Wallpaper FX выключен в shell.json → первая строка «включить», ⏎ — omarchy plugin enable ──
    first = run(env, "list", "wallpaper-fx")[1].split("\n")[0].split("\t")
    check("fx off: enable row first", len(first) > 1 and first[1] == "enable-plugin")
    run(env, "apply", "wallpaper-fx", "enable-plugin")
    check("fx off: enable-plugin calls omarchy plugin enable",
          "omarchy plugin enable kamradsmeshnyavy.background" in calls(log))
    shell = os.path.join(home, ".config/omarchy/shell.json")
    with open(shell, "w") as fh:
        json.dump({"plugins": [{"id": "kamradsmeshnyavy.background"}]}, fh)
    first = run(env, "list", "wallpaper-fx")[1].split("\n")[0].split("\t")
    check("fx on: no enable row", len(first) > 1 and first[1] != "enable-plugin")

    # ── outline: без venv — строка установки, с ним — вырезка; оба эффекта в списке ──
    rows = [r.split("\t") for r in run(env, "list", "wallpaper-fx")[1].split("\n")]
    values = [r[1] for r in rows if len(r) > 1]
    check("fx: contagion and outline listed", "contagion" in values and "outline" in values)
    check("fx: no venv → install row", "outline-install" in values and "outline-warm" not in values)
    venv_py = os.path.join(home, ".local/share/wallpaper-fx/venv/bin/python")
    os.makedirs(os.path.dirname(venv_py))
    open(venv_py, "w").close()
    values = [r.split("\t")[1] for r in run(env, "list", "wallpaper-fx")[1].split("\n") if "\t" in r]
    check("fx: venv → warm row", "outline-warm" in values and "outline-install" not in values)
    order = [r.split("\t")[1] for r in run(env, "list", "wallpaper-fx")[1].split("\n") if "\t" in r]
    check("fx: actions sit under their own header, after the transitions",
          "section:actions" in order and order.index("section:actions") < order.index("outline-warm")
          and order.index("section:transitions") < order.index("outline") < order.index("section:actions"))
    n = len(calls(log))
    run(env, "apply", "wallpaper-fx", "outline-install")
    check("fx: outline-install opens a terminal with install && warm",
          any("omarchy-launch-floating-terminal-with-presentation" in c and "install &&" in c for c in calls(log)[n:]))
    import time
    t0 = time.time()
    try:
        subprocess.run(["/usr/bin/python3", "-I", RUN, "apply", "wallpaper-fx", "outline-warm"], env=env,
                       capture_output=True, text=True, timeout=5)
        quick = time.time() - t0 < 5
    except subprocess.TimeoutExpired:
        quick = False
    check("fx: outline-warm returns at once (does not wait for the cut-out)", quick)
    cfg = os.path.join(home, ".config/omarchy/wallpaper-transition.json")
    check("fx: outline-install does not become the effect type",
          not os.path.exists(cfg) or json.load(open(cfg)).get("type") != "outline-install")

    # ── режим чтения: строка-действие и настройки во вкладке «Шейдер» ──
    renv = dict(env)
    renv.pop("XDG_STATE_HOME", None)   # состояние — только из песочницы
    _, out = run(renv, "list", "shaders")
    rows = [ln.split("\t") for ln in out.splitlines()]
    values = [r[1] for r in rows if len(r) > 1]
    check("reading: action row after toggle/next", values[:3] == ["toggle", "next", "reading"])
    check("reading: settings listed after the shaders",
          "tweak:readingTone" in values and values.index("tweak:readingTone") > values.index("reading", 3))
    run(renv, "tweak", "readingBrightness", "+")
    rcfg = os.path.join(home, ".config/omarchy/customizer/reading-mode.json")
    check("reading: tweak writes reading-mode.json", json.load(open(rcfg)).get("readingBrightness") == 45)

    # ── живые обои (owe): шаг настройки собирает ~/.config/owe/config.toml ──
    oenv = dict(renv, PATH=os.path.join(base, "stubs") + ":" + os.environ["PATH"])
    with open(os.path.join(base, "stubs", "owe"), "w") as f:
        f.write(f'#!/bin/sh\nprintf "%s\\n" "owe $*" >> "{log}"\n[ "$1" = status ] && echo \'{{"manual_pause":false}}\'\n')
    os.chmod(os.path.join(base, "stubs", "owe"), 0o755)
    run(oenv, "tweak", "oweBattery", "+")
    toml = open(os.path.join(home, ".config/owe/config.toml")).read()
    check("owe: tweak writes config.toml", 'battery_mode = "pause"' in toml and "fullscreen = true" in toml)
    check("owe: reload-config called", any(c == "owe reload-config" for c in calls(log)))
    _, out = run(oenv, "list", "wallpaper-fx")
    vals = [ln.split("\t")[1] for ln in out.splitlines() if "\t" in ln]
    check("owe: section listed before transitions", "owe-toggle" in vals and vals.index("owe-toggle") < vals.index("section:transitions"))

    # ── варианты Caelestia: правки помнятся для каждого отдельно ──
    with open(os.path.join(base, "stubs", "hyprctl"), "w") as f:
        f.write("#!/bin/sh\nexit 0\n")
    os.chmod(os.path.join(base, "stubs", "hyprctl"), 0o755)
    ccfg = os.path.join(home, ".config/omarchy/caelestia/settings.json")
    os.makedirs(os.path.dirname(ccfg), exist_ok=True)
    os.makedirs(os.path.join(home, ".local/state/omarchy"), exist_ok=True)

    def cae(change=None):
        d = json.load(open(ccfg))
        if change:
            change(d)
            json.dump(d, open(ccfg, "w"))
        return d

    json.dump({"look": {"variant": "classic"}, "general": {"weatherLocation": "X"}}, open(ccfg, "w"))
    run(oenv, "apply", "variant-reset", "Caelestia")
    check("variant: original look", cae()["bar"]["position"] == "left" and cae()["general"]["weatherLocation"] == "X")
    cae(lambda d: d["bar"].update(position="right"))
    run(oenv, "apply", "variant", "Caelestia-Slate")
    check("variant: change stays with its variant", cae()["bar"]["position"] == "top" and cae()["look"]["variant"] == "slate")
    cae(lambda d: d["bar"].update(size=50))
    run(oenv, "apply", "variant", "Caelestia")
    check("variant: change comes back", cae()["bar"]["position"] == "right" and cae()["bar"]["size"] == 40)
    run(oenv, "apply", "variant", "Caelestia-Slate")
    check("variant: the other one too", cae()["bar"]["size"] == 50)
    run(oenv, "apply", "variant-reset", "Caelestia-Slate")
    check("variant: reset", cae()["bar"]["size"] == 32 and cae()["bar"]["position"] == "top")
    run(oenv, "apply", "variant", "Caelestia")
    keep = json.load(open(os.path.join(home, ".config/omarchy/caelestia/variants.json")))
    check("variant: only what differs is kept", keep == {"Caelestia": {"bar": {"position": "right"}}})
    # Окна вплотную: свой переключатель варианта, у другого варианта его нет, после возврата — снова
    win = lambda: json.load(open(os.path.join(home, ".config/omarchy/customizer/windows.json")))
    run(oenv, "apply", "variant-reset", "Caelestia-Matrix")
    d = cae(); d["look"]["flush"] = True; json.dump(d, open(ccfg, "w"))
    run(oenv, "apply", "variant-windows", "sync")
    check("flush: on", win().get("windowFlush") is True)
    # Переключатель в оболочке: команда приходит раньше, чем сохранён файл настроек
    run(oenv, "apply", "variant-windows", "off")
    check("flush: off before the file is saved", "windowFlush" not in win() and cae()["look"]["flush"] is True)
    run(oenv, "apply", "variant-windows", "on")
    check("flush: on again", win().get("windowFlush") is True)
    run(oenv, "apply", "variant", "Caelestia-Slate")
    check("flush: other variant has none", "windowFlush" not in win() and cae()["look"]["flush"] is False)
    run(oenv, "apply", "variant", "Caelestia-Matrix")
    check("flush: comes back", win().get("windowFlush") is True and cae()["look"]["flush"] is True)
    run(oenv, "apply", "variant-reset", "Caelestia-Matrix")
    check("flush: reset", "windowFlush" not in win())
    run(oenv, "apply", "variant", "Caelestia")
    # Каждый вариант ставится целиком, и после него исходный Classic собирается без его следов
    run(oenv, "apply", "variant-reset", "Caelestia")
    classic = cae()
    for v in ("Glass", "Notch", "Zen", "Slate", "Matrix", "Islands", "Solo", "Skew", "Duo"):
        run(oenv, "apply", "variant", "Caelestia-" + v)
        there = cae()["look"]["variant"] == v.lower()
        run(oenv, "apply", "variant", "Caelestia")
        check("variant: " + v + " and back", there and cae() == classic)

    # ── свой пресет помнит райс ──
    code = ("import sys, json; sys.path.insert(0, sys.argv[1])\n"
            "from customizer import apply_ops, state, paths\n"
            "import os\n"
            "os.makedirs(state.USER_PRESETS, exist_ok=True)\n"
            "sj = paths.CONFIG / 'style.json'\n"
            "sj.write_text(json.dumps({'id': 'caelestia', 'rice': 'caelestia'}))\n"
            "apply_ops.snapshot(state.USER_PRESETS / 'own.json', 'Own'); apply_ops.tag_rice(state.USER_PRESETS / 'own.json')\n"
            "sj.write_text(json.dumps({'id': 'caelestia'}))\n"
            "apply_ops.snapshot(state.USER_PRESETS / 'plain.json', 'Plain'); apply_ops.tag_rice(state.USER_PRESETS / 'plain.json')\n"
            "def old(n, d): (state.USER_PRESETS / (n + '.json')).write_text(json.dumps(d))\n"
            "old('byStyle', {'style': 'liquid', 'look': {}}); old('byLook', {'look': {'rice': 'yami'}}); old('none', {'barSkin': 'x'})\n"
            "print(json.dumps([state.rice_of(n) for n in ('own', 'plain', 'byStyle', 'byLook', 'none', 'Caelestia-Glass')]))")
    r = subprocess.run(["/usr/bin/python3", "-I", "-c", code, os.path.join(PLUGIN, "backend")], env=env, capture_output=True, text=True)
    check("saved preset keeps its rice; old ones find it", r.stdout.strip() ==
          json.dumps(["caelestia", "", "vitreus", "yami", "", "caelestia"]) or print(r.stdout, r.stderr[-800:]))

    # ── применение своего пресета: райс остаётся, окна вплотную возвращаются, в другой райс не переходят ──
    udir = os.path.join(home, ".config/omarchy/customizer/presets")
    sj = os.path.join(home, ".config/omarchy/style.json")
    geo = {"gapsIn": 4, "gapsOut": 8, "borderSize": 1, "rounding": 12, "shadow": False, "noGaps": True}
    matrix = {"look": {"variant": "matrix", "flush": True}}
    for n, d in {"mine": {"style": "caelestia", "look": {"id": "caelestia"}, "hyprGeometry": geo, "caelestia": matrix},
                 "other": {"rice": "yami", "style": "yami", "look": {"id": "yami"}, "hyprGeometry": dict(geo, noGaps=False)}}.items():
        json.dump(d, open(os.path.join(udir, n + ".json"), "w"))
    json.dump({"id": "caelestia", "rice": "caelestia"}, open(sj, "w"))
    run(oenv, "apply", "presets", os.path.join(udir, "mine.json"))
    check("preset: rice stays", json.load(open(sj)).get("rice") == "caelestia")
    check("preset: flush windows come back", win().get("windowFlush") is True)
    run(oenv, "apply", "presets", os.path.join(udir, "other.json"))
    check("preset: other rice, no flush", json.load(open(sj)).get("rice") == "yami" and "windowFlush" not in win())

    print(f"{'OK' if not fails else 'FAIL'}; песочница: {base}")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
