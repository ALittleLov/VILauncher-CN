from pathlib import Path
from playwright.sync_api import sync_playwright
root=Path(__file__).parent
script=(root/'translate.js').read_text().strip()+'('+(root/'translations.json').read_text()+')'
with sync_playwright() as pw:
    browser=pw.chromium.launch(executable_path='/usr/bin/chromium',headless=True,args=['--no-sandbox'])
    page=browser.new_page()
    page.set_content('''<html><body><nav><button id="b" aria-label="Settings">Settings</button></nav><input id="i" value="Settings" placeholder="Search library"><pre id="log">Settings</pre><section><div class="min-w-0 flex-1"><div class="text-body text-fg" id="row">Default graphics</div></div></section><div id="name">Settings</div><div id="ed" contenteditable="true"><button>Settings</button></div><script>window.clicks=0;document.querySelector('#b').onclick=()=>window.clicks++;</script></body></html>''')
    assert page.evaluate(script)['status']=='wrong-origin'
    # Container blocks loopback navigation. Only bypass the origin gate in this DOM fixture.
    script_fixture=script.replace("if (location.hostname !== 'tauri.localhost' && location.protocol !== 'tauri:')", 'if (false)')
    print(page.evaluate(script_fixture))
    assert page.locator('#b').inner_text()=='设置'
    assert page.locator('#b').get_attribute('aria-label')=='设置'
    assert page.locator('#row').inner_text()=='默认画面设置'
    assert page.locator('#i').get_attribute('placeholder')=='搜索项目库'
    assert page.locator('#i').input_value()=='Settings'
    assert page.locator('#log').inner_text()=='Settings'
    assert page.locator('#name').inner_text()=='Settings'
    assert page.locator('#ed').inner_text()=='Settings'
    page.locator('#b').click(); assert page.evaluate('window.clicks')==1
    page.evaluate("document.querySelector('#b').firstChild.nodeValue='Update';document.querySelector('#b').setAttribute('aria-label','Update');document.body.insertAdjacentHTML('beforeend','<button id=dynamic>Play</button>')")
    assert page.locator('#b').inner_text()=='更新'
    assert page.locator('#b').get_attribute('aria-label')=='更新'
    assert page.locator('#dynamic').inner_text()=='开始游戏'
    assert page.evaluate(script_fixture)['status']=='already-active'
    page.evaluate("document.body.insertAdjacentHTML('beforeend', `<h2 id=all>All projects</h2><button id=setup>Set up</button><p id=ram class='text-caption text-fg-3'>Above the 30 GB the author reported</p><span id=gpu class='shrink-0 text-body text-fg'>Graphics card</span><p id=desc data-selectable class='text-body text-fg-3'>Settings</p><p id=raw class='font-mono text-body text-fg-3'>Installing needs Rust.</p><p id=hint class='text-body text-fg-3'>Installing needs Rust.</p>`)")
    for selector,expected in {'#all':'全部项目','#setup':'配置环境','#ram':'高于作者报告的 30 GB','#gpu':'显卡','#desc':'Settings','#raw':'Installing needs Rust.','#hint':'安装需要 Rust。'}.items():
        assert page.locator(selector).inner_text()==expected, selector
    page.goto('about:blank');assert page.evaluate(script)['status']=='wrong-origin'
    print('PASS: 22 assertions, DOM simulation only')
    browser.close()
