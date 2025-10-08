import { LightningElement, api, track } from 'lwc';

export default class MultiSlider extends LightningElement {
    @api numberOfKnobs = 2;
    @api hideLabel = false;
    @api displayTime = false;
    @track knobs = [];

    @api
    get selectedValues() {
        return this.knobLabels;
    }

    connectedCallback() {
        this.initializeKnobs();
    }

    initializeKnobs() {
        if (this.displayTime) {
            this.knobs = [
                { value: ((240 / 1140) * 100), index: 0 }, // 9:00 AM
                { value: ((720 / 1140) * 100), index: 1 }  // 5:00 PM
            ];
        } else {
            this.knobs = Array.from({ length: this.numberOfKnobs }, (_, i) => ({
                value: ((i + 1) * 100) / (this.numberOfKnobs + 1),
                index: i
            }));
        }
    }

    handleKnobChange(event) {
        const index = parseInt(event.target.dataset.index, 10);
        let value = parseInt(event.target.value, 10);

        if (index > 0 && value <= this.knobs[index - 1].value) {
            value = this.knobs[index - 1].value + 1;
        }
        if (index < this.knobs.length - 1 && value >= this.knobs[index + 1].value) {
            value = this.knobs[index + 1].value - 1;
        }

        this.knobs = this.knobs.map((knob, i) => (i === index ? { ...knob, value } : knob));
    }

    valueToTime(value) {
        const totalMinutes = Math.round((value / 100) * 1140);
        const baseTime = new Date();
        baseTime.setHours(5, 0, 0, 0);
        baseTime.setMinutes(baseTime.getMinutes() + totalMinutes);
        return baseTime.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
    }

    get rangeStyles() {
        return this.knobs.map((_, i) => {
            if (i === this.knobs.length - 1) return { id: i, style: '' };
            const start = Math.min(this.knobs[i].value, this.knobs[i + 1].value);
            const end = Math.max(this.knobs[i].value, this.knobs[i + 1].value);
            return { id: i, style: `left: ${start}%; width: ${end - start}%;` };
        });
    }

    get knobLabels() {
        return this.knobs.map(knob => {
            return this.displayTime
                ? this.valueToTime(knob.value)
                : `${Math.round(knob.value)}%`;
        });
    }
}