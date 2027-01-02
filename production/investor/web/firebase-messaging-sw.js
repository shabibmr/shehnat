// Web push for the Investor app. The server sends fixed wording plus
// {notice, recordId}; no Firebase SDK is loaded here.
self.addEventListener('push', (event) => {
  let message = {};
  try { message = event.data.json(); } catch (_) { return; }
  const data = message.data || {};
  const { title = 'SHEHNAT', body = '' } = message.notification || {};
  event.waitUntil(self.registration.showNotification(title, {
    body, data, tag: data.notificationId, icon: 'icons/Icon-192.png',
  }));
});

// Same table as NotificationMessage.destination in the app.
function destination({ notice = '', recordId = '' }) {
  const record = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(recordId);
  const forRecord = (base) => (record ? `${base}/${recordId}` : 'profile/notifications');
  if (notice === 'listing.approved' || notice === 'listing.review_closed') return forRecord('opportunities');
  if (['listing.funded', 'listing.staff_funded', 'listing.withdrawn'].includes(notice)) return forRecord('portfolio');
  if (notice === 'contribution.refunded') return 'wallet';
  const family = notice.split('.')[0];
  if (['kyc', 'manager', 'registration'].includes(family)) return 'kyc/status';
  if (['shipment', 'expense', 'overrun', 'proceeds'].includes(family)) return forRecord('portfolio');
  if (family === 'wallet') return 'wallet/add';
  if (family === 'withdrawal') return 'wallet/withdraw';
  return 'profile/notifications';
}

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  // Relative to this file, so it stays under the app's base path.
  const url = new URL(destination(event.notification.data || {}), self.location).href;
  event.waitUntil(clients.openWindow(url));
});
