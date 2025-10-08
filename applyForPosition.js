import { LightningElement, api, track } from 'lwc';
import { LightningModal } from 'lightning/modal';
import submitApplication from '@salesforce/apex/ApplicationFormController.submitApplication';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';

function sleep(ms) {
    return new Promise(resolve => setTimeout(resolve, ms));
}
export default class ApplicationForm extends NavigationMixin(LightningElement) {
    @api recordId;

    isModalOpen = true;
    
    @track showShiftSelector = false;

    firstName = '';
    lastName = '';
    email = '';
    phone = '';
    summary = '';
    sobjectType = '';

    connectedCallback() {
        const url = window.location.href;
        const parts = url.split('/');
        const recordId = parts[parts.length - 1];

        if (recordId && recordId.startsWith('1Qy')) {
            this.sobjectType = 'JobPositionShift';
        } else {
            this.sobjectType = 'JobPosition';
        }
    }

    get showScheduler() {
        return this.sobjectType === 'JobPosition';
    }

    handleInput(event) {
        const field = event.target.dataset.field;
        this[field] = event.target.value;
    }

    handleCheckboxChange(event) {
        this.showShiftSelector = event.target.checked;
    }

    async handleSubmit() {
        if (!this.firstName || !this.lastName || !this.email) {
            this.showToast('Error', 'First Name, Last Name, and Email are required.', 'error');
            return;
        }

        let startTime, endTime = null;
        
        if (this.showShiftSelector) {
            const shiftSelector = this.template.querySelector('c-multi-slider');
            startTime = shiftSelector.selectedValues[0];
            endTime = shiftSelector.selectedValues[1];
        }

        try {
            const result = await submitApplication({
                jobId: this.recordId,
                firstName: this.firstName,
                lastName: this.lastName,
                email: this.email,
                phone: this.phone,
                summary: this.summary,
                startTime,
                endTime
            });
        
            if (result.startsWith('WARNING')) {
                this.showToast('Warning', result.replace('WARNING: ', ''), 'warning');
            } else if (result.startsWith('ERROR')) {
                this.showToast('Error', result.replace('ERROR: ', ''), 'error');
            } else {
                // Success: assume result is a record ID
                this.showToast('Success', 'Application submitted successfully!', 'success');
        
                this[NavigationMixin.Navigate]({
                    type: 'standard__recordPage',
                    attributes: {
                        recordId: result,
                        objectApiName: 'JobPositionAssignment', // or the object you're targeting
                        actionName: 'view'
                    }
                });
            }
        
        } catch (err) {
            this.showToast('Error', err.body?.message || err.message, 'error');
        }
    }

    handleCancel() {
        this.isModalOpen = false;
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant
            })
        );
    }
}