"""Fifth pass: one result table per block (UC22: two), compact 9.1 summary."""
s = open('build.js', encoding='utf-8').read()
def rep(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a[:80]); s = s.replace(a, b)
rep('if (!(g.msg && g.items.length > 1) && ++shown > (opts.maxOut ?? 2)) return;',
    'if (!(g.msg && g.items.length > 1) && ++shown > (opts.maxOut ?? 1)) return;')
rep('{ strip: u.id !== "UC22" })', '{ strip: u.id !== "UC22", maxOut: u.id === "UC22" ? 2 : 1 })')
rep('return [u.id, ucTitles[u.id], m.map(x => x.split(" ")[2]).join(", "), concepts[u.id].slice(0, 3).join(", ")];\n  }), { widths: [700, 2500, 2900, 2926], size: 17 }),',
    'return [u.id, ucTitles[u.id], m.map(x => x.split(" ")[2]).join(", "), concepts[u.id].slice(0, 2).join(", ")];\n  }), { widths: [700, 2500, 2900, 2926], size: 16 }),')
open('build.js', 'w', encoding='utf-8').write(s); print("trim5 applied")
