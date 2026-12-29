// Run against the actual browser bridge with a synthetic camera and no network models.
const {chromium} = require('playwright-core');
const fs = require('node:fs');
const http = require('node:http');
const assert = require('node:assert/strict');

const server = http.createServer((request, response) => {
  response.setHeader('Content-Type', 'text/html');
  response.end(request.url.startsWith('/ar.html')
    ? fs.readFileSync('web/ar.html')
    : `<script>window.messages = [];
       onmessage = event => messages.push(JSON.parse(event.data));</script>
       <iframe src="/ar.html?mode=preview" allow="camera" width="440" height="350"></iframe>`);
});

async function smoke() {
  const browser = await chromium.launch({
    channel: 'chrome',
    args: ['--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream'],
  });
  try {
    const page = await browser.newPage();
    page.setDefaultTimeout(15000);
    await page.goto('http://127.0.0.1:' + server.address().port);
    await page.waitForFunction(() => messages.some(x => x.type === 'ready'));
    const frame = page.frames()[1];
    let id = 0;
    async function send(method, argument = null) {
      const data = {id: ++id, type: 'command', method, argument, arTryOn: true};
      await page.evaluate(data => frames[0].postMessage(JSON.stringify(data), location.origin), data);
      await page.waitForFunction(id => messages.some(x => x.id === id), id);
      const response = await page.evaluate(id => messages.find(x => x.id === id), id);
      assert.ok(!response.error, JSON.stringify(response));
      console.log(method, 'OK');
    }
    async function checkPixel(visible) {
      await frame.waitForFunction(visible => {
        const c = document.querySelector('#overlay');
        const alpha = c.getContext('2d').getImageData(c.width/2, c.height/2, 1, 1).data[3];
        return (alpha > 0) === visible;
      }, visible);
    }
    await send('start');
    assert.equal(await frame.evaluate(() => document.querySelector('video').srcObject.active), true);
    const png = await page.evaluate(() => {
      const c = document.createElement('canvas');
      c.width = 80;
      c.height = 20;
      c.getContext('2d').fillRect(0, 0, 80, 20);
      return c.toDataURL().split(',')[1];
    });
    await send('setEffectBytes', png);
    await checkPixel(true);
    await send('clearEffect');
    await checkPixel(false);
    await send('stop');
    assert.equal(await frame.evaluate(() => document.querySelector('video').srcObject), null);
    await send('start');
    await send('dispose');
    assert.equal(await frame.evaluate(() => document.querySelector('video').srcObject), null);
  } finally {
    await browser.close();
  }
}

server.listen(0, '127.0.0.1', () => {
  smoke().catch(error => {
    console.error(error);
    process.exitCode = 1;
  }).finally(() => server.close());
});
