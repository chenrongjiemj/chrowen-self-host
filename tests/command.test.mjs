import test from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {spawnSync} from 'node:child_process';
import {dirname,join} from 'node:path';
import {createCommand} from '../site/command.js';

const script=readFileSync(new URL('../install.sh',import.meta.url),'utf8');
const sha=createHash('sha256').update(script).digest('hex');
const data={script,sha,media:'/media/self-host/'};
const ip='203.0.113.10';
const git=process.platform==='win32'&&spawnSync('where.exe',['git.exe'],{encoding:'utf8'}).stdout?.split(/\r?\n/)[0];
const bash=git?join(dirname(git),'..','bin','bash.exe'):'bash';
const check=cmd=>spawnSync(bash,['-s'],{input:cmd,encoding:'utf8',windowsHide:true,timeout:15000});

test('only IPv4 can reach the shell and only a plain HTTPS origin can supply the download',()=>{
  for(const value of ['','0.0.0.0','1.2.3.4;ls','1.1.1.1\n','192.168.1.1:21116','https://1.2.3.4']){
    assert.equal(createCommand(value,data,'https://example.org'),'');
  }
  for(const origin of ['file://','http://localhost','https://a.invalid\'; echo xxx','https://a/b']){
    const cmd=createCommand(ip,data,origin);
    assert.ok(cmd.includes(script));
    assert.ok(!cmd.includes(origin));
  }
  const cmd=createCommand(ip,data,'https://example.org');
  assert.ok(cmd.includes('https://example.org/media/self-host/install.sh'));
  assert.ok(!cmd.includes(script));
  assert.ok(cmd.includes(sha));
  assert.ok(cmd.indexOf('sha256sum -c -')<cmd.indexOf('sudo bash'));
});

test('the generated paste reconstructs the script exactly and fails closed on corruption',()=>{
  // Explicitly substitute a dry-run for both privileged and unprivileged branches.
  const lines=createCommand(ip,data,'').split('\n');
  const i=lines.length-2;
  assert.match(lines[i],/^if .*sudo bash/);
  lines[i]=lines[i].replace('sudo bash','bash').replaceAll('--ip '+ip+';', '--ip '+ip+' --dry-run;');
  const cmd=lines.join('\n');
  const res=check(cmd);
  assert.equal(res.status,0,res.stderr);
  assert.ok(res.stdout.includes('仅预览')&&res.stdout.includes(ip));
  const corrupt=check(cmd.replace(sha,'0'.repeat(64)));
  assert.notEqual(corrupt.status,0);
  assert.ok(!corrupt.stdout.includes('仅预览'));
});

test('only an explicit boolean opts in to targeted UFW rules',()=>{
  for (const value of [undefined,false,'1','true',';echo bad',true]){
    const cmd=createCommand(ip,{...data,allowUfw:value},'https://example.org');
    assert.equal(cmd.includes('--allow-ufw'),value===true);
  }
});
