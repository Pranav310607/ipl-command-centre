// npm install --no-save playwright && npx playwright install chromium
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const {pathToFileURL}=require('node:url');
const path=require('node:path');
const fs=require('node:fs');

async function exercise(){
  const browser=await chromium.launch({headless:true,executablePath:process.env.CHROME_PATH||undefined});
  try{
    const page=await browser.newPage({viewport:{width:1440,height:1024}});
    page.setDefaultTimeout(4000);
    const errors=[];
    page.on('pageerror',e=>errors.push(e.message));
    page.on('requestfailed',r=>errors.push(r.url()));
    const get=s=>page.locator(s);
    const click=s=>get(s).first().click();
    const text=s=>get(s).first().innerText();
    const snap=async n=>{
      if(process.env.CAPTURE)await page.screenshot({path:path.join(process.env.CAPTURE,n+'.png')});
    };
    const fit=async()=>assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'Overflow');
    await page.goto(pathToFileURL(path.join(__dirname,'ipl_dashboard.html')).href);
    await get('.feature').waitFor();
    await snap('ipl-screen');
    for(const width of [320,360,390,420,630,768,860,1024,1120,1280,1440]){
      await page.setViewportSize({width,height:width===390?844:1024});
      await fit();
      if([390,860,1024].includes(width))await snap('ipl-'+width);
    }
    const seasons=await get('#year option').allTextContents();
    for(const label of seasons){
      await get('#year').selectOption({label});
      assert.equal(await get('.leader').count(),5);
      assert.equal(await get('.feature.final').count(),1);
      assert.doesNotMatch(await text('#page'),/undefined|NaN/);
    }
    await get('#year').selectOption('2026');
    assert.match(await text('.result'),/RCB won by 5 wickets/);
    await click('[data-move="1"]');
    assert.match(await text('.feature-head'),/QUALIFIER 2/i);
    await click('[data-move="-1"]');
    await get('.plot input').press('Home');
    assert.match(await text('output'),/GT 13\/0.*RCB 5\/0/);
    await click('.cta');
    await click('[data-inning="1"]');
    assert.match(await text('#detail'),/Kohli/);
    await snap('ipl-card');
    await click('#detail [data-player]');
    assert.match(await text('#detail'),/Innings log/);
    await page.keyboard.press('Escape');
    await click('[data-metric="wickets"]');
    await click('a[href="#players"]');
    await get('#filter').fill('Bumrah');
    assert.match(await text('tbody'),/Bumrah/);
    const pending=page.waitForEvent('download');
    await click('[data-export]');
    const file=await pending;
    assert.match(fs.readFileSync(await file.path(),'utf8'),/Bumrah/);
    await click('a[href="#matches"]');
    await get('#team').selectOption('GT');
    await get('#league').check();
    assert.equal(await get('.match').count(),14);
    await get('#filter').fill('xxxxxxx');
    assert.equal(await get('.empty').count(),1);
    await click('a[href="#compare"]');
    await click('[data-scope="all"]');
    assert.ok(await get('.match').count()>3);
    await get('[data-pair="0"]').selectOption('RCB');
    assert.equal(await get('[data-pair="1"]').inputValue(),'GT');
    await click('#search');
    await get('#query').fill('kohli');
    await get('#query').press('Enter');
    assert.match(await text('#dialog-title'),/Kohli/);
    await click('.log');
    assert.match(await text('#detail'),/Batting/);
    await click('[data-close]');
    await page.setViewportSize({width:360,height:740});
    for(const section of ['matches','players','compare','overview']){
      await click('nav a[href="#'+section+'"]');
      await get('nav a[aria-current][href="#'+section+'"]').waitFor();
      await fit();
    }
    await click('.cta');
    await click('[data-inning="1"]');
    await snap('ipl-mobile-card');
    await page.keyboard.press('Escape');
    assert.deepEqual(errors,[]);
    console.log('OK',seasons.length,'seasons, scorecards, filters, CSV, comparison, search and responsive layout');
  }finally{await browser.close()}
}
exercise().catch(e=>{console.error(e);process.exitCode=1});
