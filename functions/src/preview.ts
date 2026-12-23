// Expose only complete, correctly escaped leading JSON strings. A partial
// preview is never persisted. The final object still goes through validation.
export type Preview = {correctedText:string; improvedText?:string};
const token = /^(?:null|"(?:[^"\\\u0000-\u001f]|\\(?:["\\/bfnrt]|u[0-9a-fA-F]{4}))*")(?=\s*[,}])/u;
export function previewer(source:string, emit:(value:Preview)=>void) {
  let phase=0;
  let correctedText='';
  let rest='';
  return (delta:string)=>{
    if(phase===2) return;
    rest+=delta;
    if(!/[,}]/.test(delta)) return;
    while(phase<2) {
      const prefix=phase===0?/^\s*\{\s*"correctedText"\s*:\s*/:/^\s*,\s*"improvedText"\s*:\s*/;
      const start=rest.match(prefix);
      if(!start) return;
      const match=rest.slice(start[0].length).match(token);
      if(!match) return;
      const value=JSON.parse(match[0]);
      if(value!==null && !value.trim()) return;
      rest=rest.slice(start[0].length+match[0].length);
      if(phase++===0) {
        correctedText=value??source;
        emit({correctedText});
      } else emit({correctedText,improvedText:value??correctedText});
    }
  };
}
