# Usage: python tests/local-ui-smoke.py /path/to/prototype_1.html
from pathlib import Path
from bs4 import BeautifulSoup
from playwright.sync_api import sync_playwright
import tempfile, sys, os
base=Path(__file__).resolve().parents[1]; html=BeautifulSoup(Path(sys.argv[1]).read_text(),'html.parser'); html.style.string= (base/'Wapp/resources/css/atlas.css').read_text(); html.script.decompose()
root=html.new_tag('div',id='fwir-atlas',attrs={'data-theme':'dark'})
for item in list(html.body.contents):root.append(item.extract())
html.body.append(root)
btn=html.new_tag('button',id='btnServerReview');btn.string='SSR';root.select_one('.top-actions').append(btn)
review=BeautifulSoup('<div id="atlas-server-review" hidden><button id="atlas-review-close">Close</button><button id="atlas-review-use-local">Use loaded JSON locally</button><button id="atlas-review-clear">Clear</button><form id="atlas-review-form"><textarea id="atlas-review-json"></textarea></form><section id="atlas-server-result"></section></div>','html.parser');root.append(review)
script=html.new_tag('script');script.string=(base/'Wapp/resources/js/atlas-browser.js').read_text();html.body.append(script)
with tempfile.TemporaryDirectory() as d:
  path=Path(d)/'harness.html';path.write_text(str(html))
  with sync_playwright() as p:
    browser=p.chromium.launch(executable_path=os.environ.get('CHROMIUM_PATH','/usr/bin/chromium'),headless=True,args=['--no-sandbox'])
    page=browser.new_page(viewport={'width':1450,'height':900});errs=[];requests=[]
    page.on('pageerror',lambda e:errs.append(str(e)));page.on('request',lambda r:requests.append(r.url))
    page.set_content(str(html)); page.locator('#jsonInput').set_input_files(str(base/'tests/specimen.json'))
    page.wait_for_function("document.querySelector('#statStates').textContent==='3'")
    assert page.locator('.node-group').count()==3
    assert page.locator('#statRoutes').inner_text()=='2'
    page.locator('#btnTrace').click();page.locator('[data-action=trace-next]').first.click();assert page.locator('#traceSteps button').count()==2
    page.locator('#btnTraceClose').click();page.locator('#modeNetwork').click();assert page.locator('#graphModeTitle').inner_text()=='Relationship topology'
    page.locator('[data-view=library]').click();assert page.locator('.data-card').count()>=1
    page.locator('[data-view=audit]').click();assert page.locator('.issue-row').count()==1
    page.locator('#markdownInput').set_input_files(str(base/'tests/SKILL.md'));page.locator('[data-view=source]').click();page.wait_for_function("document.querySelector('.source-sheet-head .pill')?.textContent==='SHA-256 verified'")
    page.locator('#btnServerReview').click();page.locator('#atlas-review-use-local').click();assert 'atlas-smoke' in page.locator('#atlas-review-json').input_value()
    # Simulate the HTML returned by atlasDocument (not a live HTMX round trip).
    payload=(base/'tests/specimen-rev2.json').read_text()
    page.evaluate("""payload=>{const region=document.createElement('section');region.id='atlas-catalog-result';const t=document.createElement('textarea');t.id='atlas-catalog-document';t.value=payload;const b=document.createElement('button');b.dataset.atlasLoadRevision='33333333-3333-4333-8333-333333333333';b.textContent='Load into explorer';region.append(t,b);document.querySelector('#atlas-server-review').prepend(region);} """,payload)
    page.locator('[data-atlas-load-revision]').click()
    page.wait_for_function("document.querySelector('#workflowTitle').textContent.includes('second revision')")
    assert page.locator('#statusMessage').inner_text()=='Shared catalog revision · inspected locally'
    assert page.locator('#atlas-server-review').is_hidden()
    assert not errs,errs
    assert all(not url.startswith(('http://','https://')) for url in requests),requests
    browser.close();print('PASS: Chromium local harness — JSON import, graph, trace, network layout, semantics, assurance, source hash, review prefill, mock catalog revision loaded into graph; no HTTP requests or JS errors')
