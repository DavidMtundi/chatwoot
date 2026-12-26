const files = import.meta.glob('../locale/fr/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
