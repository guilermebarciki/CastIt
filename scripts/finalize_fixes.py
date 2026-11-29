from pathlib import Path
root = Path(__file__).resolve().parents[1]
# Owned scene helpers must not retain their owner. No externally retained helper
# may dereference an unowned parent after a queued callback.
edits = {
 "CastIt/Drawing/CustomScene.swift": [("var parent: SKScene!", "unowned let parent: SKScene")],
 "CastIt/Controllers/SpellManager.swift": [("private let parent: SKNode", "private unowned let parent: SKNode")],
 "CastIt/Controllers/SparkTouch.swift": [("private var parent: SKNode", "private unowned let parent: SKNode")],
 "CastIt/Controllers/AudioManager.swift": [
  ("let parent: SKScene", "private weak var parent: SKScene?"),
  ("parent.run(projetile)", "parent?.run(projetile)"),
  ("DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {\n            self.parent.run(self.impact)", "DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in\n            guard let self = self else { return }\n            self.parent?.run(self.impact)"),
  ("parent.run(dying)", "parent?.run(dying)")],
 "CastIt/Controllers/EnemyController.swift": [
  ("private var parent: SKNode", "private unowned let parent: SKNode"),
  ("private var gameScene: GameScene", "private unowned let gameScene: GameScene"),
  ("let controller:EnemySpawner", "unowned let controller:EnemySpawner"),
 ],
}
for path, pairs in edits.items():
 p = root/path
 s = p.read_text()
 for old,new in pairs:
  assert old in s, (path, old)
  s = s.replace(old,new)
 p.write_text(s)
# Remove the enemy immediately; a delayed index can be invalid after another
# kill or a reset. Animation completion does not need the controller or scene.
p = root/"CastIt/Controllers/EnemyController.swift"
s = p.read_text()
a = s.index("        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {\n            let e = self.enemySpawned.remove(at: enemyInxex)")
b = s.index("    func setBoosAnimation", a)
s = s[:a] + '''        guard enemySpawned.indices.contains(enemyInxex) else { return }
        let enemy = enemySpawned.remove(at: enemyInxex)
        let sprite = enemy.sprite
        gameScene.audioManager.playDyingSound()
        sprite.physicsBody = nil
        sprite.run(SKAction.sequence([
            SKAction.wait(forDuration: 0.2),
            SKAction.group([
                SKAction.rotate(byAngle: 1, duration: 0.2),
                SKAction.fadeOut(withDuration: 0.2)
            ]),
            SKAction.removeFromParent()
        ]))
    }

''' + s[b:]
p.write_text(s)
# Stop touch-based spell work while paused.
p = root/"CastIt/GameScene.swift"
s = p.read_text()
s = s.replace("        guard let touch = touches.first?.location(in: self) else { return }", "        guard !isGamePaused, touches.first != nil else { return }")
s = s.replace("    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {", "    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {\n        guard !isGamePaused, status == .playing else { return }")
s = s.replace("    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {", "    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {\n        guard !isGamePaused else { return }")
# New intro must start unpaused before recreating visuals, as in legacy flow.
p.write_text(s)
# Use existing compact adaptive banners to avoid covering play area; still
# supported in Ads 13, with deprecation explicitly recorded in validation.
# Make Crashlytics upload opt-in and provide every documented input.
p = root/"CastIt.xcodeproj/project.pbxproj"
s = p.read_text()
s = s.replace('\\${BUILD_DIR%/Build/*}', '${BUILD_DIR%/Build/*}')
s = s.replace('if [ \\"$ACTION\\" = install ] && [ \\"$CODE_SIGNING_ALLOWED\\" != NO ]; then',
 'if [ \\"$ACTION\\" = install ] && [ \\"$CODE_SIGNING_ALLOWED\\" != NO ] && [ \\"$CASTIT_UPLOAD_SYMBOLS\\" = YES ]; then')
s = s.replace('''\t\t\t\t"${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}/Contents/Resources/DWARF/${TARGET_NAME}",''',
'''\t\t\t\t"${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}",
\t\t\t\t"${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}/Contents/Resources/DWARF/${PRODUCT_NAME}",
\t\t\t\t"${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}/Contents/Info.plist",
\t\t\t\t"$(TARGET_BUILD_DIR)/$(EXECUTABLE_PATH)",''')
p.write_text(s)
