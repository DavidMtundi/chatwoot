const files = import.meta.glob('../locale/ja/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
