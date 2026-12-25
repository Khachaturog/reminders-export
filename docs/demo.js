(() => {
  "use strict";
  const lists = ["personal","reading","work"];
  const records = [
    {id:"1",listID:"personal",list:"Personal",title:"Plan a weekend trip",notes:"Look at train schedules",due:"2026-12-28",completed:false},
    {id:"2",listID:"personal",list:"Personal",title:"Pick up groceries",notes:"Tea and fruit",due:"",completed:false},
    {id:"3",listID:"reading",list:"Reading",title:"Read a new design article",url:"https://example.com/design",due:"",completed:false},
    {id:"4",listID:"work",list:"Work",title:"Review project notes",due:"2026-12-30",completed:false}
  ];
  const enabled = new Set(lists), selected = new Set(records.map(r => r.id));
  const controls = [...document.querySelectorAll("[data-list]")];
  const tasks = [...document.querySelectorAll("[data-task]")];
  const formatButtons = [...document.querySelectorAll("[data-format]")];
  const all = document.getElementById("toggle-all");
  const count = document.getElementById("demo-count");
  const pre = document.getElementById("demo-code");
  const label = document.getElementById("demo-file");
  const download = document.getElementById("demo-download");
  let format = "json", output = "";
  const visible = () => records.filter(r => enabled.has(r.listID));
  const chosen = () => visible().filter(r => selected.has(r.id));
  const csvEscape = x => '"' + String(x ?? "").replaceAll('"','""') + '"';
  const serialize = rs => {
    if (format === "json") return JSON.stringify(rs, null, 2);
    if (format === "csv") {
      const fields = ["list","title","notes","url","due","completed"];
      return [fields.join(","),...rs.map(r=>fields.map(k=>csvEscape(r[k])).join(","))].join("\r\n") + "\r\n";
    }
    const parts = ["# Sample reminders"];
    for(const id of lists) {
      const group = rs.filter(r=>r.listID===id);
      if(!group.length) continue;
      parts.push("", "## "+group[0].list);
      for(const r of group) {
        parts.push("- [ ] "+r.title);
        if(r.due) parts.push("  - Due: "+r.due);
        if(r.notes) parts.push("  - Notes: "+r.notes);
        if(r.url) parts.push("  - URL: "+r.url);
      }
    }
    return parts.join("\n")+"\n";
  };
  function render() {
    controls.forEach(c=> {
      const rs = records.filter(r=>r.listID === c.dataset.list);
      const n = rs.filter(r=>selected.has(r.id)).length;
      c.checked = enabled.has(c.dataset.list);
      c.indeterminate = c.checked && n < rs.length;
    });
    tasks.forEach(t=>{
      const r=records.find(r=>r.id===t.dataset.task);
      t.checked=selected.has(r.id);
      t.closest(".task-row").hidden=!enabled.has(r.listID);
    });
    const rs=chosen();
    count.textContent=rs.length+" selected";
    all.textContent=enabled.size===lists.length && selected.size===records.length ? "Clear all" : "Select all";
    formatButtons.forEach(b=>b.setAttribute("aria-pressed",String(b.dataset.format===format)));
    label.textContent="."+format;
    output=serialize(rs);
    pre.textContent=output;
    download.disabled=rs.length===0;
  }
  controls.forEach(c=>c.addEventListener("change",()=>{
    if(c.checked){enabled.add(c.dataset.list);records.filter(r=>r.listID===c.dataset.list).forEach(r=>selected.add(r.id));}
    else {enabled.delete(c.dataset.list);records.filter(r=>r.listID===c.dataset.list).forEach(r=>selected.delete(r.id));}
    render();
  }));
  tasks.forEach(t=>t.addEventListener("change",()=>{if(t.checked) selected.add(t.dataset.task);else selected.delete(t.dataset.task); render();}));
  all.addEventListener("click",()=> {
    const clear=enabled.size===lists.length && selected.size===records.length;
    enabled.clear();selected.clear();
    if(!clear){lists.forEach(x=>enabled.add(x));records.forEach(r=>selected.add(r.id));}
    render();
  });
  formatButtons.forEach(b=>b.addEventListener("click",()=>{format=b.dataset.format;render();}));
  download.addEventListener("click",()=>{
    if(!chosen().length) return;
    const types={json:"application/json",csv:"text/csv;charset=utf-8",md:"text/markdown;charset=utf-8"};
    const blob=new Blob([format==="csv"?"\uFEFF":"",output],{type:types[format]});
    const url=URL.createObjectURL(blob), a=document.createElement("a");
    a.href=url;a.download="example-reminders."+format;
    document.body.append(a);a.click();a.remove();
    setTimeout(()=>URL.revokeObjectURL(url),500);
  });
  render();
})();
