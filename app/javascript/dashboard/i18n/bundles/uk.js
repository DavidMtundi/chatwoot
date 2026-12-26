const files = import.meta.glob('../locale/uk/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
