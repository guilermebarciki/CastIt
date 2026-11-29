from pathlib import Path
root = Path(__file__).resolve().parents[1]
paths = list((root/"CastIt/Components").glob("*.swift")) + [root/"CastIt/Scenes/MenuScene/MenuSceneViewController.swift"]
for p in paths:
 s = p.read_text()
 old = "scroll.heightAnchor.constraint(equalToConstant: 408 * 0.8),\n            scroll.widthAnchor.constraint(equalToConstant: 537 * 0.8),"
 if old not in s:
  continue
 controller = p.name == "MenuSceneViewController.swift"
 width = "view.safeAreaLayoutGuide.widthAnchor" if controller else "widthAnchor"
 height = "view.safeAreaLayoutGuide.heightAnchor" if controller else "heightAnchor"
 new = f"""scroll.widthAnchor.constraint(lessThanOrEqualToConstant: 537 * 0.8),
            scroll.heightAnchor.constraint(lessThanOrEqualTo: {height}, constant: -16),
            scroll.widthAnchor.constraint(lessThanOrEqualTo: {width}, constant: -24),
            scroll.widthAnchor.constraint(equalTo: scroll.heightAnchor, multiplier: 537.0 / 408.0),
            preferredScrollWidth,"""
 s = s.replace(old,new)
 # Identify the layout method preceding the replaced constraints.
 pos = s.index("preferredScrollWidth,")
 a = s.rfind("        NSLayoutConstraint.activate([",0,pos)
 s = s[:a] + """        let preferredScrollWidth = scroll.widthAnchor.constraint(equalToConstant: 537 * 0.8)
        preferredScrollWidth.priority = .defaultHigh
""" + s[a:]
 p.write_text(s)
