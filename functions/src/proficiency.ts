export const levels = ['A1','A2','B1','B2','C1','C2'];
export const skills = ['Grammar','Vocabulary','Sentence structure','Meaning and nuance','Natural expression','Spelling and punctuation'];

export const rubric = `
For scored translations include "skills", exactly six integer ratings from 0 to 4, in this order:
${skills.join(', ')}.
Use the supplied task level. 4 = fully meets the target, 3 = slight lapse, 2 = several
errors but intelligible, 1 = major weakness, 0 = absent or unusable. Judge each independently.
Meaning includes facts, stance, implications and register. A reversal or omission of a key
fact scores at most 1 for meaning. Do not penalise valid alternatives or optional style.
For unrelated text, a copied source or gibberish give zeros throughout. Do not credit
unsupported complexity. If the task is too flawed to judge, mark defective instead.`;

export function ratings(value: unknown, verdict: string) {
  if (!Array.isArray(value) || value.length !== 6 ||
      !value.every(n => Number.isInteger(n) && n >= 0 && n <= 4)) return {};
  if (['correct','style'].includes(verdict) && value[3] < 3) return {};
  if (['incorrect','objective'].includes(verdict) && value.every(n => n === 4)) return {};
  return {skills: value as number[]};
}

export function assignment(level:string, body:Record<string,unknown>) {
  const pos = levels.indexOf(level);
  const exam = body.assessment === true;
  const count = body.stretch ?? 0;
  if (typeof count !== 'number' || !Number.isInteger(count) || count < 0 ||
      count > 3 || (count && (exam || pos === levels.length-1))) {
    throw new Error('Invalid level mix');
  }
  const plan = Array.from({length:5},(_,i)=> i < 5-count ? level : levels[pos+1]);
  const focus = skills.find(s=>s===body.focus);
  const passage = exam && pos >= 3;
  const instructions = `
Follow this exact level order: ${plan.join(', ')}.
A1 short everyday clauses. A2 simple connected routines. B1 narrate events and reasons.
B2 contrast views, conditions and consequences. C1 use abstract reasoning, unstated
implications, concessions and precise register. C2 use subtle irony or multiple layers of meaning.
${focus && !exam ? 'Focus especially on '+focus+' in fresh contexts.' : ''}
${exam ? 'Independent assessment. Use new situations and vary grammar. No clues in the question.' : ''}
${passage ? 'Item 5 must be a coherent passage of two or three sentences with a clear argument.' : ''}`;
  return {plan, instructions, passage};
}
