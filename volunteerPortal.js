import { LightningElement, track } from 'lwc';
import getInitiatives from '@salesforce/apex/VolunteerPortalController.getInitiatives';
import getPositions from '@salesforce/apex/VolunteerPortalController.getPositions';
import getShifts from '@salesforce/apex/VolunteerPortalController.getShifts';
import signUpForShift from '@salesforce/apex/VolunteerPortalController.signUpForShift';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class VolunteerPortal extends LightningElement {
  // ----- DATA -----
  @track initiatives = [];
  @track positions = [];
  @track shifts = [];

  // ----- SELECTION -----
  selectedInitiativeId;
  selectedInitiativeName;
  selectedPositionId;
  currentPositionName;
  selectedShiftId;
  selectedShiftName;

  // ----- MODAL -----
  showModal = false;
  saving = false;
  form = { first: '', last: '', email: '' };

  // ----- LIFECYCLE -----
  connectedCallback() {
    this.loadInitiatives();
  }

  // ----- LOADERS -----
  async loadInitiatives() {
    try {
      const raw = await getInitiatives();
      this.initiatives = raw.map(i => this.toInitiativeVM(i));
    } catch (e) {
      this.toast('Error', e.body?.message || e.message, 'error');
    }
  }

  async selectInitiative(e) {
    this.selectedInitiativeId = e.currentTarget.dataset.id;
    const chosen = this.initiatives.find(i => i.id === this.selectedInitiativeId);
    this.selectedInitiativeName = chosen?.name || 'Event';
    this.selectedPositionId = null;
    this.shifts = [];
    try {
      this.positions = await getPositions({ volunteerInitiativeId: this.selectedInitiativeId });
      this.template.querySelector('.section-title.subtle')?.scrollIntoView({ behavior: 'smooth' });
    } catch (e) {
      this.toast('Error', e.body?.message || e.message, 'error');
    }
  }

  async selectPosition(e) {
    this.selectedPositionId = e.currentTarget.dataset.id;
    const chosen = this.positions.find(p => p.id === this.selectedPositionId);
    this.currentPositionName = chosen?.name || 'Position';
    try {
      const raw = await getShifts({ jobPositionId: this.selectedPositionId });
      this.shifts = raw.map(s => this.toShiftVM(s));
      this.template.querySelectorAll('.section-title.subtle')[1]?.scrollIntoView({ behavior: 'smooth' });
    } catch (e) {
      this.toast('Error', e.body?.message || e.message, 'error');
    }
  }

  // ----- BREADCRUMBS / NAV -----
  get breadcrumbs() {
    const items = [];
    if (this.selectedInitiativeId) items.push({ id: this.selectedInitiativeId, label: this.selectedInitiativeName, showArrow: !!this.selectedPositionId });
    if (this.selectedPositionId) items.push({ id: this.selectedPositionId, label: this.currentPositionName, showArrow: false });
    return items;
  }
  backToEvents = () => {
    this.positions = [];
    this.selectedInitiativeId = null;
    this.selectedInitiativeName = null;
  };
  backToPositions = () => {
    this.shifts = [];
    this.selectedPositionId = null;
    this.currentPositionName = null;
  };
  onCrumbClick = (e) => {
    const id = e.currentTarget.dataset.id;
    if (id === this.selectedInitiativeId) { this.backToPositions(); }
  };

  // ----- MODAL / SIGNUP -----
  openSignup = (e) => {
    this.selectedShiftId = e.currentTarget.dataset.id;
    this.selectedShiftName = e.currentTarget.dataset.name;
    this.showModal = true;
  };
  closeIfBackdrop = (e) => { if (e.target.classList.contains('modal-backdrop')) this.closeModal(); };
  stop = (e) => e.stopPropagation();
  closeModal = () => { this.showModal = false; this.saving = false; };
  onInput = (e) => { this.form[e.currentTarget.dataset.field] = e.detail.value; };

  async submitSignup() {
    try {
      this.saving = true;
      await signUpForShift({ shiftId: this.selectedShiftId, firstName: this.form.first, lastName: this.form.last, email: this.form.email });
      this.toast('You’re in!', 'Thanks for volunteering 🙌', 'success');
      this.closeModal();
    } catch (e) {
      this.toast('Error', e.body?.message || e.message, 'error');
      this.saving = false;
    }
  }

  // ----- VIEW-MODEL HELPERS -----
  formatDate(d) {
    if (!d) return '';
    try { return new Intl.DateTimeFormat('en-US', { month: 'short', day: '2-digit', year: 'numeric' }).format(new Date(d)); }
    catch { return d; }
  }
  formatTime(t) {
    if (!t) return '';
    const hhmmss = String(t).split('.')[0]; // "14:30:00"
    const [h, m] = hhmmss.split(':').map(x => parseInt(x, 10));
    const date = new Date(); date.setHours(h || 0, m || 0, 0, 0);
    try { return new Intl.DateTimeFormat('en-US', { hour: 'numeric', minute: '2-digit' }).format(date); }
    catch { return hhmmss; }
  }
  toInitiativeVM(i) {
    return {
      ...i,
      dateRange: (this.formatDate(i.startDate) || '') + (i.endDate ? ` → ${this.formatDate(i.endDate)}` : '')
    };
  }
  toShiftVM(s) {
    const max = s.maximumAttendeesCount || 0;
    const rem = s.remainingCapacity ?? 0;
    const filled = max ? Math.max(0, max - rem) : 0;
    const pct = max ? Math.round((filled / max) * 100) : 0;

    const datePart = this.formatDate(s.startDate) || '';
    const timePart = (this.formatTime(s.startTime) || '') + (s.endTime ? ` – ${this.formatTime(s.endTime)}` : '');

    return {
      ...s,
      displayTitle: [datePart, timePart].filter(Boolean).join(' • ') || s.name, // friendly title
      dateText: (this.formatDate(s.startDate) || '') + (s.endDate ? ` → ${this.formatDate(s.endDate)}` : ''),
      timeText: (this.formatTime(s.startTime) || '') + (s.endTime ? ` – ${this.formatTime(s.endTime)}` : ''),
      capText: `${rem} / ${max}`,
      fillStyle: `width:${pct}%;`
    };
  }

  // ----- TOAST -----
  toast(title, message, variant) {
    this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
  }
}