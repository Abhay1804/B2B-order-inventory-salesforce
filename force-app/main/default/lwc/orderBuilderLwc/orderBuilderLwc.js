import { LightningElement, wire, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import getInventoryItems from '@salesforce/apex/OrderBuilderController.getInventoryItems';
import getAccounts from '@salesforce/apex/OrderBuilderController.getAccounts';
import createPurchaseOrder from '@salesforce/apex/OrderBuilderController.createPurchaseOrder';

export default class OrderBuilderLwc extends NavigationMixin(LightningElement) {
    searchKey = '';
    selectedCategory = 'All';
    selectedAccountId = '';
    isSubmitting = false;

    @track inventoryItems = [];
    @track accountOptions = [];
    @track cart = [];

    categoryOptions = [
        { label: 'All Categories', value: 'All' },
        { label: 'Electronics', value: 'Electronics' },
        { label: 'Furniture', value: 'Furniture' },
        { label: 'Office Supplies', value: 'Office Supplies' },
        { label: 'Accessories', value: 'Accessories' }
    ];

    @wire(getInventoryItems, { searchKey: '$searchKey', category: '$selectedCategory' })
    wiredInventory({ error, data }) {
        if (data) {
            this.inventoryItems = data;
        } else if (error) {
            this.showToast('Error', 'Could not load inventory items.', 'error');
        }
    }

    @wire(getAccounts)
    wiredAccounts({ error, data }) {
        if (data) {
            this.accountOptions = data.map((acc) => ({
                label: acc.Name,
                value: acc.Id
            }));
        } else if (error) {
            this.showToast('Error', 'Could not load customer accounts.', 'error');
        }
    }

    get hasItems() {
        return this.inventoryItems && this.inventoryItems.length > 0;
    }

    get isCartEmpty() {
        return this.cart.length === 0;
    }

    get grandTotal() {
        return this.cart.reduce((sum, item) => sum + item.lineTotal, 0);
    }

    get isSubmitDisabled() {
        return this.isCartEmpty || !this.selectedAccountId || this.isSubmitting;
    }

    handleSearchChange(event) {
        this.searchKey = event.target.value;
    }

    handleCategoryChange(event) {
        this.selectedCategory = event.detail.value;
    }

    handleAccountChange(event) {
        this.selectedAccountId = event.detail.value;
    }

    handleAddToCart(event) {
        const itemId = event.currentTarget.dataset.id;
        const product = this.inventoryItems.find((item) => item.Id === itemId);
        if (!product) return;

        if (product.Stock_Quantity__c <= 0) {
            this.showToast('Out of Stock', `${product.Name} is currently out of stock.`, 'warning');
            return;
        }

        const existingIndex = this.cart.findIndex((c) => c.inventoryItemId === itemId);
        if (existingIndex > -1) {
            const current = this.cart[existingIndex];
            if (current.quantity + 1 > product.Stock_Quantity__c) {
                this.showToast('Stock Limit Reached', `Only ${product.Stock_Quantity__c} units available.`, 'warning');
                return;
            }
            const updated = {
                ...current,
                quantity: current.quantity + 1,
                lineTotal: (current.quantity + 1) * current.unitPrice
            };
            this.cart = [
                ...this.cart.slice(0, existingIndex),
                updated,
                ...this.cart.slice(existingIndex + 1)
            ];
        } else {
            this.cart = [
                ...this.cart,
                {
                    inventoryItemId: product.Id,
                    name: product.Name,
                    unitPrice: product.Unit_Price__c,
                    maxStock: product.Stock_Quantity__c,
                    quantity: 1,
                    lineTotal: product.Unit_Price__c
                }
            ];
        }
    }

    handleIncreaseQty(event) {
        const itemId = event.currentTarget.dataset.id;
        this.cart = this.cart.map((c) => {
            if (c.inventoryItemId === itemId) {
                if (c.quantity + 1 > c.maxStock) {
                    this.showToast('Stock Limit Reached', `Only ${c.maxStock} units available.`, 'warning');
                    return c;
                }
                const newQty = c.quantity + 1;
                return { ...c, quantity: newQty, lineTotal: newQty * c.unitPrice };
            }
            return c;
        });
    }

    handleDecreaseQty(event) {
        const itemId = event.currentTarget.dataset.id;
        this.cart = this.cart
            .map((c) => {
                if (c.inventoryItemId === itemId) {
                    const newQty = c.quantity - 1;
                    return { ...c, quantity: newQty, lineTotal: newQty * c.unitPrice };
                }
                return c;
            })
            .filter((c) => c.quantity > 0);
    }

    handleRemoveItem(event) {
        const itemId = event.currentTarget.dataset.id;
        this.cart = this.cart.filter((c) => c.inventoryItemId !== itemId);
    }

    async handleCreateOrder() {
        this.isSubmitting = true;
        try {
            const payload = this.cart.map((c) => ({
                inventoryItemId: c.inventoryItemId,
                quantity: c.quantity,
                unitPrice: c.unitPrice
            }));

            const newOrderId = await createPurchaseOrder({
                accountId: this.selectedAccountId,
                cartItemsJson: JSON.stringify(payload)
            });

            this.showToast('Success', 'Purchase Order created successfully!', 'success');
            this.cart = [];

            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: newOrderId,
                    objectApiName: 'Purchase_Order__c',
                    actionName: 'view'
                }
            });
        } catch (error) {
            const message = error?.body?.message || 'Unable to create Purchase Order.';
            this.showToast('Error', message, 'error');
        } finally {
            this.isSubmitting = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}