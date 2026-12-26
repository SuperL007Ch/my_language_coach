(() => {
  'use strict';
  window.coachDesktop = window.coachDesktop === true;
  const base = window.coachBase = window.coachProduction ? '/coach-api' : 'http://127.0.0.1:1455';
  const post = async (path, body) => {
    const response = await fetch(base + path, {
    method: 'POST', headers: {'content-type':'application/json','x-local-coach':'1'},
    body: JSON.stringify(body), cache: 'no-store'
    });
    if (response.status === 401 && location.protocol === 'https:') location.replace('/');
    return response;
  };
  const versions = new Map();
  async function history(key, action, data) {
    if (!key.startsWith('account:') || key.length <= 8) throw Error('Sign in first.');
    const account = key.slice(8);
    const response = await post('/history', {account, action: action === 'export' ? 'load' : action, revision:versions.get(key), data});
    const result = await response.json();
    if (!response.ok) throw Error(result.error || 'Could not save your history.');
    if (action !== 'export') versions.set(key, result.revision);
    return result;
  }

  window.coachDb = {
    async load(key) {
      let result = await history(key, 'load');
      if (!result.revision && location.protocol !== 'https:') {
        const previous = await window.legacyCoach.load(key);
        if (previous) result = await history(key,'recover',JSON.parse(previous));
      }
      return result.data ? JSON.stringify(result.data) : '';
    },
    async save(key, value) {
      await history(key,'save',JSON.parse(value));
      return true;
    },
    async remove(key) {
      await history(key,'delete');
      await window.legacyCoach.remove(key);
      return true;
    },
    async manage(account, action) {
      const key = 'account:' + account;
      try {
        if (action === 'export') {
          const result = await history(key,'export');
          if (!result.data) return 'No saved history yet.';
          const file = new Blob([JSON.stringify({account,data:result.data})], {type:'application/json'});
          const link = document.createElement('a');
          link.href = URL.createObjectURL(file);
          link.download = 'coach-history-' + Date.now() + '.json';
          link.click();
          setTimeout(() => URL.revokeObjectURL(link.href),30000);
          return 'Backup download requested. Keep the file private.';
        }
        let data;
        if (action === 'browser') {
          const raw = await window.legacyCoach.load(key);
          if (!raw) return 'No older records for this account in this browser profile.';
          data = JSON.parse(raw);
        } else if (action === 'import') {
          const picker = document.createElement('input');
          picker.type = 'file';
          const file = await new Promise(resolve => {
            picker.onchange = () => resolve(picker.files[0]);
            picker.oncancel = () => resolve(null);
            picker.click();
          });
          if (!file) return 'Import cancelled.';
          if (file.size > 16000000) return 'File too large.';
          const backup = JSON.parse(await file.text());
          if (backup.account !== account) return 'This file does not match your account.';
          data = backup.data;
        } else return 'Unknown action.';
        if (!confirm('Merge saved learning records into your current history? Existing results take priority.')) return 'Cancelled.';
        const result = await history(key,'recover',data);
        return 'Merged. Total texts: '+result.data.corrections.length+', exercises: '+result.data.attempts.length+'.';
      } catch (_) {
        return 'History action failed. Check the account, backup and backend. Reload before trying again.';
      }
    }
  };

  window.streamGerman = async (text, preview, language = "de") => {
    const response = await post('/correction/stream',{text,language});
    if (!response.ok) return JSON.stringify({error:'Check the local backend and restart it after updating.'});
    const reader = response.body.getReader();
    const decoder = new TextDecoder();
    let buffer = '';
    try {
      while (true) {
        const {value,done} = await reader.read();
        buffer += decoder.decode(value,{stream:!done});
        const lines = buffer.split('\n');
        buffer = lines.pop();
        for (const line of lines) {
          if (!line.trim()) continue;
          const event = JSON.parse(line);
          if (event.error || event.result) return line;
          if (event.preview) preview(JSON.stringify(event.preview));
        }
        if (done) throw Error('Incomplete correction.');
      }
    } finally { reader.releaseLock(); }
  };
})();
