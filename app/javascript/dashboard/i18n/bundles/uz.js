const files = import.meta.glob('../locale/uz/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
