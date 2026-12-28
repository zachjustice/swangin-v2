const find = selector => document.querySelector(selector)
const species = ['Fox','Bear','Squirrel','Panda','Raccoon']
const raccoon = species.indexOf('Raccoon')
const columns = [0,1,2,3]
const order = [0,1,raccoon,2,3]
const styles = {
  base:['Reference','Original','Round eyes, smooth cheeks and an upturned mouth.'],
  a:['A','Trail','Short fur strokes, broken markings and a level gaze.'],
  b:['B','Bristle','Swept tufts, layered cheeks and heavier brows.'],
  c:['C','Woodcut','Angular muzzles, brushed planes and low lids.']
}
const views = {
  rest:'Portrait', front:'Front', turn:'Turn', profile:'Profile',
  focus:'Effort', joy:'Victory', full:'Full body', picker:'In game'
}
const plate = new URLSearchParams(location.search).has('sheet')
const dialog = find('#detail')
const film = find('#film')
const video = find('#film video')
const compact = matchMedia('(max-width: 700px), (max-height: 530px)')
const play = find('#play')
const time = find('#time')
const original = find('#original')
const shot = find('#shot')
const buttons = []
const defaultPicks = readPicks('cbcbc')
let picks = defaultPicks.slice()
let view = 'rest'
let selected = 'a'
let animal = 0

function create(tag, classes, value) {
  const node = document.createElement(tag)
  node.className = classes
  if (value) node.textContent = value
  return node
}

function option(parent, name, title, action) {
  const node = create('button','',title)
  node.type = 'button'
  node.value = name
  node.addEventListener('click',action)
  parent.append(node)
}

function indicate(root, value) {
  root.querySelectorAll('button').forEach(node => node.setAttribute('aria-pressed',node.value === value))
}

function design(key) {
  const [letter,name] = styles[key]
  return key === 'base' ? name : letter + ' · ' + name
}

function file(key, index, angle) {
  if (index === raccoon) {
    const stem = key === 'c' ? 'woodcut' : 'raccoon'
    return angle === 'picker' ? 'picker/' + stem + '.jpg' : 'poses/' + stem + '-' + angle + '.webp'
  }
  if (angle === 'picker') {
    return 'picker/' + key + '-' + species[index].toLowerCase() + '.jpg'
  }
  return 'poses/' + key + '-' + angle + '.webp'
}

function picture(key,index,angle) {
  const frame = create('span', angle === 'picker' ? 'scene' : index === raccoon ? 'portrait solo' : 'portrait')
  const image = new Image()
  image.draggable = false
  image.src = file(key,index,angle)
  image.style.setProperty('--animal',index)
  image.alt = [design(key),species[index],views[angle]].join(' · ')
  frame.append(image)
  return frame
}

function switchView(next) {
  view = next
  indicate(find('#views'),view)
  find('#legend').textContent = view === 'rest' ? 'Resting pose' : views[view]
  find('#reference img').src = file('c',raccoon,view === 'picker' ? 'rest' : view)
  if (!find('#mix').hidden) return updateLineup()
  for (const [button,key,index] of buttons) {
    button.replaceChildren(picture(key,index,view),create('span','caption',species[index]))
  }
}

function refreshDetail() {
  const alternative = animal === raccoon ? 'c' : selected
  const angle = shot.value
  const pair = find('.pair')
  pair.classList.toggle('menu',angle === 'picker')
  pair.replaceChildren()
  find('#subject').textContent = species[animal]
  find('#choices').hidden = animal === raccoon
  indicate(find('#choices'),alternative)
  for (const key of ['base',alternative]) {
    const item = create('figure','')
    item.append(picture(key,animal,angle),create('figcaption','',design(key)))
    pair.append(item)
  }
}

function inspect(index,key,angle = view) {
  animal = index
  selected = key === 'base' ? defaultPicks[index] : key
  shot.value = angle
  refreshDetail()
  dialog.showModal()
  dialog.scrollTop = 0
}

function refreshPick(index) {
  const seat = find('#seat-'+index)
  const key = picks[index]
  seat.querySelector('select').value = key
  const angles = [view,view === 'full' ? 'rest' : 'full']
  seat.querySelectorAll('.card').forEach((button,i) => {
    const angle = angles[i]
    button.replaceChildren(picture(key,index,angle))
    button.setAttribute('aria-label',[species[index],design(key),views[angle]].join(' · '))
    button.onclick = () => inspect(index,key,angle)
  })
}

function updateLineup() {
  for (let index = 0; index < species.length; index++) refreshPick(index)
}

function readPicks(code) {
  const slots = code.length === 4 ? columns : order
  const result = species.map(() => 'base')
  slots.forEach((index,i) => {
    if (code[i] !== '0') result[index] = code[i]
  })
  return result
}

function lineupLink() {
  return '#lineup=' + order.map(index => picks[index] === 'base' ? '0' : picks[index]).join('')
}

function savePicks() {
  history.replaceState(null,'',lineupLink())
  find('#restore').disabled = picks.every((key,i) => key === defaultPicks[i])
}

function addSlot(index) {
  const seat = create('figure','seat')
  seat.id = 'seat-'+index
  const label = create('label','')
  label.append(create('span','',species[index]))
  const select = create('select','')
  select.setAttribute('aria-label',species[index]+' design')
  const options = index === raccoon ? ['base','c'] : Object.keys(styles)
  for (const key of options) select.add(new Option(design(key),key))
  select.addEventListener('change',() => {
    picks[index] = select.value
    refreshPick(index)
    savePicks()
  })
  label.append(select)
  seat.append(label,create('button','card'),create('button','card'))
  find('#mix').append(seat)
}

function mode() {
  const lineup = location.hash !== '#compare'
  find('#comparison').hidden = lineup
  find('#mix').hidden = !lineup
  find('.toggle').hidden = lineup
  find('#restore').hidden = !lineup
  find('#mode').textContent = lineup ? 'Compare styles →' : '← Your lineup'
  find('#mode').href = lineup ? '#compare' : lineupLink()
  find('h1').textContent = lineup ? 'Ranger lineup' : 'Ranger heads'
  if (lineup) {
    const match = location.hash.match(/^#lineup=([abc0]{2}[c0]?[abc0]{2})$/)
    picks = match ? readPicks(match[1]) : defaultPicks.slice()
    savePicks()
  }
  switchView(view)
}

function step(amount) {
  if (find('#mix').hidden) animal = (animal + amount + species.length) % species.length
  else {
    animal = order[(order.indexOf(animal) + amount + order.length) % order.length]
    selected = picks[animal] === 'base' ? defaultPicks[animal] : picks[animal]
  }
  refreshDetail()
}

function playback() {
  video.controls = !compact.matches
  find('#playback').hidden = video.hidden || !compact.matches
}

function startVideo() {
  video.play().catch(() => play.textContent = 'Play')
}

function showCast(take) {
  indicate(find('#takes'),take)
  const still = find('#ensemble')
  const motion = take === 'motion'
  video.hidden = !motion
  still.hidden = motion
  playback()
  find('#credits').classList.toggle('rear',take === 'rear')
  if (motion) startVideo()
  else {
    video.pause()
    still.src = 'cast-' + take + '.jpg'
    still.alt = 'Featured lineup in full costume from the ' + take
  }
}

function addRow(key) {
  const [letter,name,words] = styles[key]
  const row = create('section','row')
  row.id = key
  const label = create('div','annotation')
  label.append(create('p','kicker',key === 'base' ? letter : 'Option ' + letter),
    create('h2','',name),create('p','',words))
  row.append(label)
  for (const i of columns) {
    const button = create('button','card')
    button.type = 'button'
    button.setAttribute('aria-label','Compare ' + name.toLowerCase() + ' ' + species[i].toLowerCase())
    button.addEventListener('click',() => inspect(i,key))
    buttons.push([button,key,i])
    row.append(button)
  }
  find('#study').append(row)
}

for (const [key,title] of Object.entries(views)) {
  option(find('#views'),key,title,() => switchView(key))
  shot.add(new Option(title,key))
}
for (const [key,[letter,name]] of Object.entries(styles)) {
  addRow(key)
  if (key !== 'base') option(find('#choices'),key,letter + ' · ' + name,() => {
    selected = key
    refreshDetail()
  })
}
document.body.classList.toggle('sheet',plate)
for (const index of order) {
  addSlot(index)
  const credit = create('span','',species[index])
  credit.append(create('b','',styles[defaultPicks[index]][1]))
  find('#credits').append(credit)
}
for (const [key,name] of Object.entries({motion:'In motion',front:'Front',rear:'Back'})) {
  option(find('#takes'),key,name,() => showCast(key))
}
window.addEventListener('hashchange',mode)
find('#restore').addEventListener('click',() => {
  picks = defaultPicks.slice()
  updateLineup()
  savePicks()
})
original.checked = plate
find('#base').hidden = !plate
original.addEventListener('change',() => find('#base').hidden = !original.checked)
find('#reference').addEventListener('click',() => inspect(raccoon,'c'))
find('.prev').addEventListener('click',() => step(-1))
find('.next').addEventListener('click',() => step(1))
find('#preview').addEventListener('click',event => {
  if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return
  event.preventDefault()
  film.showModal()
  showCast('motion')
})
film.addEventListener('close',() => video.pause())
compact.addEventListener('change',playback)
play.addEventListener('click',() => video.paused ? startVideo() : video.pause())
video.addEventListener('play',() => play.textContent = 'Pause')
video.addEventListener('pause',() => play.textContent = 'Play')
video.addEventListener('loadedmetadata',() => time.max = video.duration)
video.addEventListener('timeupdate',() => time.value = video.currentTime)
time.addEventListener('input',() => video.currentTime = time.valueAsNumber)
shot.addEventListener('change',refreshDetail)
document.querySelectorAll('dialog').forEach(panel => {
  panel.querySelector('.close').addEventListener('click',() => panel.close())
  panel.addEventListener('click',event => {
    if (event.target !== panel) return
    const r = panel.getBoundingClientRect()
    if (event.clientX < r.left || event.clientX > r.right || event.clientY < r.top || event.clientY > r.bottom) panel.close()
  })
})
dialog.addEventListener('keydown',event => {
  if (event.target === shot) return
  if (event.key === 'ArrowLeft') step(-1)
  if (event.key === 'ArrowRight') step(1)
})
mode()
